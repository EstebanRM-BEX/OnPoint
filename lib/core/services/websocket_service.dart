import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:injectable/injectable.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:wms_app/core/services/barcodes_inventario_cache_service.dart';
import 'package:wms_app/core/services/interfaces/i_websocket_service.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_barcode/barcodes_inventario_repository.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_product/product_inventario_repository.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_product/product_inventario_table.dart';
import 'package:wms_app/src/presentation/providers/db/models/response_products_model.dart';

@LazySingleton(as: IWebSocketService)
class WebSocketService implements IWebSocketService {
  WebSocketService();

  // --- VARIABLES DE ESTADO ---
  WebSocketChannel? _channel;
  bool _isConnected = false;
  bool _isConnecting = false;
  bool _isSubscribed = false;
  bool _manuallyDisconnected = false;

  // --- VARIABLES DE RECONEXIÓN ---
  int _reconnectAttempts = 0;
  Timer? _reconnectTimer;
  StreamSubscription<dynamic>? _channelSubscription;

  // --- SEGUNDO PLANO ---
  /// Margen antes de cerrar la conexión: la cámara o un diálogo del sistema
  /// también pausan la app y no vale la pena reconectar por eso.
  @visibleForTesting
  Duration backgroundGrace = const Duration(seconds: 30);
  AppLifecycleListener? _lifecycle;
  Timer? _backgroundTimer;
  bool _suspended = false;

  /// Última notificación recibida: al reconectar se piden las posteriores,
  /// para recuperar lo que llegó con la conexión cerrada (mientras el
  /// servidor las conserve).
  int _lastNotificationId = 0;

  /// Las actualizaciones se aplican de a una y en orden: al recuperar varias
  /// del mismo producto, en paralelo una vieja podía ganarle a una nueva.
  Future<void> _pendingUpdates = Future.value();

  // Stream para exponer los mensajes a la UI
  final StreamController<dynamic> _messageController =
      StreamController.broadcast();

  // Stream para exponer el estado de conexión al BLoC
  final StreamController<WebSocketConnectionStatus> _statusController =
      StreamController.broadcast();

  @override
  Stream<dynamic> get messages => _messageController.stream;

  @override
  Stream<WebSocketConnectionStatus> get connectionStatus =>
      _statusController.stream;

  /// Inicia la conexión al WebSocket
  @override
  Future<void> connect() async {
    _lifecycle ??= AppLifecycleListener(
      onPause: _onAppPaused,
      onResume: _onAppResumed,
    );

    // 1. Validaciones previas
    final bool isLoggedIn = await PrefUtils.getIsLoggedIn();
    if (!isLoggedIn) return;

    // En segundo plano no se conecta; si ya estamos conectados (o
    // conectando), no hacemos nada
    if (_suspended || _isConnected || _isConnecting) return;

    _manuallyDisconnected = false;
    _isConnecting = true;

    try {
      // 2. Obtener credenciales y URL base
      final String enterpriseUrl = await PrefUtils.getEnterprise();
      final String rawCookie = await PrefUtils.getCookie();

      if (enterpriseUrl.isEmpty || rawCookie.isEmpty) {
        debugPrint("⛔ WebSocket: Faltan datos (URL o Cookie).");
        return;
      }

      // 3. Extraer solo session_id de la cookie
      // La cookie viene con formato: session_id=valor; Path=/; HttpOnly
      // Solo necesitamos: session_id=valor
      String sessionId = '';
      List<String> cookies = rawCookie.split(',');
      for (var c in cookies) {
        if (c.contains('session_id=')) {
          sessionId = c.split(';')[0].trim();
          break;
        }
      }

      if (sessionId.isEmpty) {
        debugPrint("⛔ WebSocket: No se pudo extraer session_id de la cookie.");
        return;
      }

      // 4. Transformación de URL (https -> wss y agregar /websocket)
      // Quitamos la barra final '/' si existe para evitar doble slash
      String cleanBaseUrl = enterpriseUrl.endsWith('/')
          ? enterpriseUrl.substring(0, enterpriseUrl.length - 1)
          : enterpriseUrl;

      // Reemplazamos protocolo y agregamos endpoint
      String socketUrl = cleanBaseUrl.replaceFirst('https://', 'wss://');
      socketUrl += '/websocket';

      // debugPrint("🔄 WebSocket: Intentando conectar a $socketUrl");
      // debugPrint("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
      // debugPrint("📋 HEADERS DE CONEXIÓN:");
      // debugPrint("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");

      // 5. Preparar HEADERS (Crucial para que el servidor acepte la conexión)
      final Map<String, dynamic> headers = {
        'Cookie': sessionId, // Solo session_id=valor
        'Origin':
            cleanBaseUrl, // El servidor verifica de dónde viene la petición
      };

      // 5. Conectar usando IOWebSocketChannel
      final channel = IOWebSocketChannel.connect(
        Uri.parse(socketUrl),
        headers: headers,
        pingInterval:
            const Duration(seconds: 10), // Ping para mantener viva la conexión
      );
      _channel = channel;

      // connect() no espera el handshake: si el servidor lo rechaza (ej. 400),
      // el error queda sin capturar y llega a Crashlytics como fatal. Se espera
      // aquí para que caiga en el catch y siga el backoff normal.
      await channel.ready;

      // Se desconectó, o la app pasó a segundo plano, durante el handshake.
      if (_manuallyDisconnected || _suspended) {
        channel.sink.close();
        _channel = null;
        return;
      }

      _isConnected = true;
      // Conexión exitosa: resetear contador de reintentos
      _reconnectAttempts = 0;
      _reconnectTimer?.cancel();

      // 6. Escuchar eventos
      _channelSubscription = channel.stream.listen(
        (data) {
          _handleMessage(data);
        },
        onDone: () {
          _resetConnectionState();
          // debugPrint('🔴 ══════════════ WEBSOCKET CERRADO ══════════════');
          // debugPrint('⚠️  El servidor cerró la conexión (onDone)');
          // debugPrint('═════════════════════════════════════════════════');
          _scheduleReconnect();
        },
        onError: (error) {
          _resetConnectionState();
          // debugPrint('🔴 ══════════════ WEBSOCKET ERROR ════════════════');
          // debugPrint('❌ Error: $error');
          // debugPrint('═════════════════════════════════════════════════');
          _scheduleReconnect();
        },
      );

      // debugPrint('🟢 ══════════════ WEBSOCKET CONECTADO ══════════════');
      // debugPrint('🔗 URL: $socketUrl');
      // debugPrint('🍪 Session: $sessionId');
      // debugPrint('════════════════════════════════════════════════════');
      // debugPrint("✅ WebSocket: Conexión física establecida.");
      _statusController.add(WebSocketConnectionStatus.connected);

      // 7. Intentar suscripción automática
      _subscribeToChannel();
    } catch (e) {
      _resetConnectionState();
      _channel = null;
      debugPrint("❌ WebSocket: no se pudo conectar: $e");
      _scheduleReconnect();
    } finally {
      _isConnecting = false;
    }
  }

  /// Envía el JSON para suscribirse al canal específico
  void _subscribeToChannel() {
    // 🛡️ VALIDACIÓN: Si ya estamos suscritos, evitamos enviar basura al servidor
    if (_isSubscribed) {
      debugPrint("✋ WebSocket: Ya estás suscrito, omitiendo solicitud.");
      return;
    }

    final subscriptionPayload = {
      "event_name": "subscribe",
      "data": {
        "channels": ["pda_product_catalog"],
        "last": _lastNotificationId
      }
    };

    // debugPrint("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
    // debugPrint("📤 ENVIANDO SUSCRIPCIÓN AL SERVIDOR:");
    // debugPrint("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
    // debugPrint("📦 Payload: ${jsonEncode(subscriptionPayload)}");
    // debugPrint("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
    sendMessage(jsonEncode(subscriptionPayload));
  }

  /// Procesa cada mensaje que llega del servidor
  void _handleMessage(dynamic data) {
    debugPrint('');
    debugPrint('🟢 ══════════════ WEBSOCKET MESSAGE ══════════════');
    debugPrint('📥 RAW: $data');
    debugPrint('════════════════════════════════════════════════════');
    debugPrint('');

    try {
      final dynamic decoded = jsonDecode(data);

      if (decoded is List) {
        // Mensajes de notificación del servidor (ej. actualizaciones de producto)
        for (final item in decoded) {
          if (item is! Map<String, dynamic>) continue;
          final id = item['id'];
          if (id is int && id > _lastNotificationId) _lastNotificationId = id;
          final msg = item['message'];
          if (msg is! Map<String, dynamic>) continue;
          if (msg['type'] != 'notification') continue;
          final payload = msg['payload'];
          if (payload is! Map<String, dynamic>) continue;
          if (payload['action'] == 'update') {
            final wsData = payload['data'];
            if (wsData is Map<String, dynamic>) {
              _enqueueProductUpdate(wsData);
            }
          }
        }
      } else if (decoded is Map<String, dynamic>) {
        debugPrint("📦 Contenido JSON:");
        debugPrint(const JsonEncoder.withIndent('  ').convert(decoded));

        if (decoded['event_name'] == 'subscription_succeeded' ||
            decoded['event_name'] == 'subscribe_success') {
          _isSubscribed = true;
        }
      }
    } catch (e) {
      debugPrint("📦 Contenido RAW (no es JSON válido): ${data.toString()}");
      _statusController.add(WebSocketConnectionStatus.error);
    }

    // Se avisa después de escribir en SQLite: quien escucha recarga de ahí.
    _pendingUpdates = _pendingUpdates.then((_) {
      if (!_messageController.isClosed) _messageController.add(data);
    });
  }

  void _enqueueProductUpdate(Map<String, dynamic> wsData) {
    _pendingUpdates = _pendingUpdates.then((_) async {
      // La sesión se cerró con actualizaciones en cola: la BD ya no es suya.
      if (_manuallyDisconnected) return;
      try {
        await _handleProductUpdate(wsData);
      } catch (e, s) {
        debugPrint('❌ WebSocket: error aplicando producto: $e\n$s');
      }
    });
  }

  /// Compara el producto recibido por WS con SQLite y actualiza los campos que cambiaron
  Future<void> _handleProductUpdate(Map<String, dynamic> wsData) async {
    final int? productId = wsData['product_id'] as int?;
    if (productId == null) return;

    final productRepo = ProductInventarioRepository();
    final Product? current = await productRepo.getProductById(productId);

    if (current == null) {
      // Producto nuevo: el backend reusa el mismo evento "update" tanto
      // para altas como para modificaciones — si no existe en SQLite,
      // insertarlo completo en vez de ignorarlo.
      final newProduct = Product.fromMap(wsData);
      await productRepo.insertProductosInventario([newProduct]);
      debugPrint(
          '🆕 WS: producto nuevo id=$productId ("${newProduct.name}") insertado en BD local.');

      final List<dynamic> newBarcodes =
          wsData['other_barcodes'] as List<dynamic>? ?? [];
      final List<BarcodeInventario> toInsertNew = [];
      for (final wb in newBarcodes) {
        if (wb is! Map<String, dynamic>) continue;
        final String wsBarcode = wb['barcode']?.toString() ?? '';
        if (wsBarcode.isEmpty) continue;
        toInsertNew.add(BarcodeInventario(
            barcode: wsBarcode, idProduct: productId, cantidad: wb['cantidad']));
      }
      if (toInsertNew.isNotEmpty) {
        await BarcodesInventarioRepository().insertOrUpdateBarcodes(toInsertNew);
        // Recién se escribieron barcodes nuevos en SQLite: se invalida el
        // cache de barcodes en memoria para que el próximo getAll() los
        // traiga frescos.
        getIt<BarcodesInventarioCacheService>().invalidate();
      }
      return;
    }

    final String label = '"${current.name}" (id: $productId)';
    final Map<String, dynamic> updatedFields = {};

    // Compara un campo simple (como string) y registra si cambió
    void check(
        String fieldName, String column, dynamic storedVal, dynamic wsVal) {
      final String stored = storedVal?.toString() ?? '';
      final String incoming = wsVal?.toString() ?? '';
      if (stored != incoming) {
        updatedFields[column] = wsVal;
        debugPrint('🔄 Producto $label — "$fieldName": "$stored" → "$incoming"');
      }
    }

    check('name', ProductInventarioTable.columnProductName, current.name,
        wsData['name']);
    check('code', ProductInventarioTable.columnProductCode, current.code,
        wsData['code']);
    check('barcode', ProductInventarioTable.columnBarcode, current.barcode,
        wsData['barcode']);
    check('tracking', ProductInventarioTable.columnProductracking,
        current.tracking, wsData['tracking']);
    check('uom', ProductInventarioTable.columnUom, current.uom, wsData['uom']);
    check('weight', ProductInventarioTable.columnWeight, current.weight,
        wsData['weight']);
    check('weight_uom_name', ProductInventarioTable.columnWeightUomName,
        current.weightUomName, wsData['weight_uom_name']);
    check('volume', ProductInventarioTable.columnVolume, current.volume,
        wsData['volume']);
    check('volume_uom_name', ProductInventarioTable.columnVolumeUomName,
        current.volumeUomName, wsData['volume_uom_name']);
    check('category', ProductInventarioTable.columnCategory, current.category,
        wsData['category']);
    check('location_id', ProductInventarioTable.columnLocationId,
        current.locationId, wsData['location_id']);
    check('location_name', ProductInventarioTable.columnLocationName,
        current.locationName, wsData['location_name']);
    check('lot_id', ProductInventarioTable.columnLotId, current.lotId,
        wsData['lot_id']);
    check('lot_name', ProductInventarioTable.columnLotName, current.lotName,
        wsData['lot_name']);
    check('quantity', ProductInventarioTable.columnQuantity, current.quantity,
        wsData['quantity']);
    check('expiration_time', ProductInventarioTable.columnExpirationDate,
        current.expirationTime, wsData['expiration_time']);

    // use_expiration_date: SQLite guarda 0/1, WS envía bool — normalizar antes de comparar
    final int storedUseExp =
        (current.useExpirationDate == true || current.useExpirationDate == 1)
            ? 1
            : 0;
    final int wsUseExp = wsData['use_expiration_date'] == true ? 1 : 0;
    if (storedUseExp != wsUseExp) {
      updatedFields[ProductInventarioTable.columnUseExpirationDate] = wsUseExp;
      debugPrint(
          '🔄 Producto $label — "use_expiration_date": "$storedUseExp" → "$wsUseExp"');
    }

    if (updatedFields.isNotEmpty) {
      await productRepo.updateProductFields(productId, updatedFields);
      debugPrint(
          '✅ Producto $label — ${updatedFields.length} campo(s) actualizado(s) en BD.');
    } else {
      debugPrint('✅ Producto $label — sin cambios de campos.');
    }

    // ── Barcodes ──────────────────────────────────────────────────────────────
    final barcodesRepo = BarcodesInventarioRepository();
    final List<BarcodeInventario> storedBarcodes =
        await barcodesRepo.getBarcodesProduct(productId);
    final List<dynamic> wsBarcodes =
        wsData['other_barcodes'] as List<dynamic>? ?? [];

    // Índice de barcodes actuales: barcode → cantidad
    final Map<String, dynamic> storedMap = {
      for (final b in storedBarcodes) b.barcode.toString(): b.cantidad,
    };

    final List<BarcodeInventario> toInsert = [];
    bool barcodesChanged = false;

    for (final wb in wsBarcodes) {
      if (wb is! Map<String, dynamic>) continue;
      final String wsBarcode = wb['barcode']?.toString() ?? '';
      if (wsBarcode.isEmpty) continue;
      final dynamic wsCantidad = wb['cantidad'];

      if (!storedMap.containsKey(wsBarcode)) {
        toInsert.add(BarcodeInventario(
            barcode: wsBarcode, idProduct: productId, cantidad: wsCantidad));
        debugPrint(
            '🔄 Producto $label — nuevo barcode: "$wsBarcode" (cantidad: $wsCantidad)');
      } else if (storedMap[wsBarcode].toString() != wsCantidad.toString()) {
        await barcodesRepo.updateBarcodeCantidad(productId, wsBarcode, wsCantidad);
        barcodesChanged = true;
        debugPrint(
            '🔄 Producto $label — barcode "$wsBarcode" cantidad: "${storedMap[wsBarcode]}" → "$wsCantidad"');
      }
    }

    if (toInsert.isNotEmpty) {
      await barcodesRepo.insertOrUpdateBarcodes(toInsert);
      barcodesChanged = true;
    }

    if (barcodesChanged) {
      // Recién se escribieron barcodes en SQLite: se invalida el cache de
      // barcodes en memoria para que el próximo getAll() los traiga
      // frescos.
      getIt<BarcodesInventarioCacheService>().invalidate();
    }
  }

  /// Envía datos al servidor
  @override
  void sendMessage(dynamic data) {
    if (_isConnected && _channel != null) {
      _channel!.sink.add(data);
    } else {
      debugPrint("⚠️ WebSocket: No se pudo enviar mensaje (Desconectado).");
    }
  }

  /// Programa una reconexión con backoff exponencial (1s, 2s, 4s … hasta 30s)
  void _scheduleReconnect() {
    if (_manuallyDisconnected || _suspended) return;
    _reconnectTimer?.cancel();
    final delay = Duration(seconds: min(30, pow(2, _reconnectAttempts).toInt()));
    _reconnectAttempts++;
    // debugPrint(
    //     '🔄 WebSocket: Reconectando en ${delay.inSeconds}s (intento $_reconnectAttempts)…');
    _statusController.add(WebSocketConnectionStatus.reconnecting);
    _reconnectTimer = Timer(delay, () async {
      await connect();
    });
  }

  /// Resetea las banderas de estado (Útil para reconexiones)
  void _resetConnectionState() {
    _isConnected = false;
    _isSubscribed = false;
  }

  /// Cierra el canal actual sin que su `onDone` dispare una reconexión.
  void _closeChannel() {
    _channelSubscription?.cancel();
    _channelSubscription = null;
    _channel?.sink.close();
    _channel = null;
    _resetConnectionState();
  }

  void _onAppPaused() {
    _backgroundTimer?.cancel();
    _backgroundTimer = Timer(backgroundGrace, _suspend);
  }

  void _onAppResumed() {
    _backgroundTimer?.cancel();
    if (!_suspended) return;
    _suspended = false;
    _reconnectAttempts = 0;
    if (!_manuallyDisconnected) unawaited(connect());
  }

  /// En segundo plano la conexión (ping, reconexiones y escrituras en la BD)
  /// gasta CPU y Android termina cerrando la app por eso.
  void _suspend() {
    _suspended = true;
    _reconnectTimer?.cancel();
    // Un handshake en curso lo resuelve connect() cuando termine.
    if (_isConnecting || _manuallyDisconnected) return;
    _closeChannel();
    _statusController.add(WebSocketConnectionStatus.disconnected);
  }

  /// Cierra la conexión manualmente (no programa reconexión)
  @override
  void disconnect() {
    _manuallyDisconnected = true;
    _reconnectTimer?.cancel();
    // Otra sesión puede ser de otro servidor: sus ids no sirven.
    _lastNotificationId = 0;
    _closeChannel();
    _statusController.add(WebSocketConnectionStatus.disconnected);
    debugPrint("🔌 WebSocket: Desconectado manualmente.");
  }

  /// Limpieza total al destruir el servicio
  @override
  void dispose() {
    _backgroundTimer?.cancel();
    _lifecycle?.dispose();
    _lifecycle = null;
    disconnect();
    _messageController.close();
    _statusController.close();
  }
}
