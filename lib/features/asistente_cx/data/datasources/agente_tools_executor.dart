import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_transferencia.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/documentos_operacion.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/documentos_asignados.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/pedidos_cliente.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/informe_documentos.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/informe_operacion.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/asistente_remote_data_source.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/local/transferencia_borrador_db.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/permisos_herramientas.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/resumen_productos_data_source.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/terminar_recepcion.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/ubicacion_cercana.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/ficha_resumen.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/permisos_usuario.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/producto_encontrado.dart';
import 'package:wms_app/features/info_rapida/data/models/info_rapida_remote_model.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida_params.dart';
import 'package:wms_app/features/info_rapida/domain/usecases/actualizar_producto_usecase.dart';
import 'package:wms_app/features/info_rapida/domain/usecases/actualizar_ubicacion_usecase.dart';
import 'package:wms_app/features/info_rapida/presentation/utils/info_rapida_format.dart';
import 'package:wms_app/features/inventario/domain/entities/lote_producto_inventario.dart';
import 'package:wms_app/features/inventario/domain/usecases/enviar_producto_inventario.dart';
import 'package:wms_app/features/inventario/domain/usecases/get_lotes_producto.dart';
import 'package:wms_app/features/user/data/models/user_configuration_model.dart';
import 'package:wms_app/features/user/domain/entities/user_configuration.dart';
// Las secciones de la pantalla de permisos son la única fuente de nombres y
// explicaciones de cada permiso.
import 'package:wms_app/features/user/presentation/models/permission_section.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/core/services/productos_sync_service.dart';
import 'package:wms_app/core/services/terceros_download_service.dart';
import 'package:wms_app/core/usecases/usecase.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_expedicion.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/descarga_datos.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/filtro_documentos.dart';
import 'package:wms_app/features/packaging_types/domain/usecases/get_packaging_types_usecase.dart';
import 'package:wms_app/features/user/domain/usecases/get_user_locations.dart';
import 'package:wms_app/features/user/domain/usecases/get_user_novelties.dart';
import 'package:wms_app/src/api/api_request_service.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/src/presentation/views/recepcion/data/recepcion_repository.dart';

/// Lo que devuelve una herramienta: [respuesta] va al agente; [info] es el
/// producto o ubicación tipado para mostrarlo en el chat.
class ResultadoHerramienta {
  final Map<String, dynamic> respuesta;
  final InfoRapida? info;
  final List<ProductoEncontrado> encontrados;
  final List<OpcionElegible> opciones;
  final FichaResumen? ficha;
  final PermisosUsuario? permisos;
  final InformeOperacion? informe;
  const ResultadoHerramienta(
    this.respuesta, {
    this.info,
    this.encontrados = const [],
    this.opciones = const [],
    this.ficha,
    this.permisos,
    this.informe,
  });
}

/// Ejecuta en la app las Client functions del agente, con la sesión de Odoo
/// del usuario logueado y los mismos endpoints que ya usa la app.
///
/// Devuelve siempre un mapa: lo que el agente recibe como respuesta de la
/// herramienta. Los errores van como `{"error": "..."}` para que el agente
/// los explique en vez de cortar la conversación.
class AgenteToolsExecutor implements PuertoTransferencia {
  final ApiRequestService _api;
  final ResumenProductosDataSource _resumen;
  late final AgenteTransferencia _transferencia;
  AgenteToolsExecutor(this._api, {ResumenProductosDataSource? resumen, TransferenciaBorradorDb? borrador})
      : _resumen = resumen ?? ResumenProductosDataSource() {
    _transferencia = AgenteTransferencia(this, db: borrador);
  }

  /// Tope de ubicaciones que se le pasan al agente en un listado.
  static const int _maxUbicaciones = 10;

  /// [confirmar] se usa en las herramientas que modifican datos: sin la
  /// confirmación del usuario no se cambia nada.
  Future<ResultadoHerramienta> ejecutar(
    LlamadaHerramienta llamada, {
    ConfirmarAccion? confirmar,
    void Function(String estado)? onEstado,
  }) async {
    final especial = switch (llamada.nombre) {
      'actualizar_producto' => () => _actualizarProducto(llamada.args, confirmar),
      'actualizar_ubicacion' => () => _actualizarUbicacion(llamada.args, confirmar),
      'lotes_de_producto' => () => _lotesDeProducto(llamada.args),
      'codigo_conteo' => () => _codigoConteo(llamada.args),
      'registrar_conteo' => () => _registrarConteo(llamada.args, confirmar),
      'mis_permisos' => () => _misPermisos(llamada.args),
      'info_dispositivo' => _infoDispositivo,
      'consultar_documento' => () => _consultarDocumento(llamada.args),
      'pedidos_de_cliente' => () => _pedidosDeCliente(llamada.args),
      'documentos_asignados' => () => _documentosAsignados(llamada.args),
      'buscar_documentos' => () => _buscarDocumentos(llamada.args),
      'abrir_documento' => () => _abrirDocumento(llamada.args),
      'descargar_datos' => () => _descargarDatos(llamada.args, confirmar, onEstado),
      'terminar_expedicion' => () => AgenteExpedicion().terminar(llamada.args, confirmar),
      'validar_expedicion' => () => AgenteExpedicion().validar(llamada.args, confirmar),
      'expediciones' => () => AgenteExpedicion().expediciones(llamada.args),
      'elegir_opcion' => () async => elegirOpcion(llamada.args),
      'informe_documentos' => () => _informeDocumentos(llamada.args),
      'terminar_recepcion' => () => _terminarRecepcion(llamada.args, confirmar),
      'ubicacion_mas_cercana' => () => _masCercana(llamada.args),
      _ => null,
    };
    if (PermisosHerramientas.controladas.contains(llamada.nombre)) {
      final motivo = await _bloqueo(llamada.nombre);
      if (motivo != null) return ResultadoHerramienta(_error(motivo));
    }
    if (AgenteTransferencia.nombres.contains(llamada.nombre)) {
      try {
        final r = await _transferencia.ejecutar(llamada.nombre, llamada.args, confirmar);
        return ResultadoHerramienta(r.respuesta, ficha: r.ficha);
      } on SocketException {
        return ResultadoHerramienta(_error('Sin conexión con el servidor del WMS.'));
      } catch (e) {
        return ResultadoHerramienta(_error('Error en ${llamada.nombre}: $e'));
      }
    }
    if (especial != null) {
      try {
        return await especial();
      } on SocketException {
        return ResultadoHerramienta(_error('Sin conexión con el servidor del WMS.'));
      } catch (e) {
        return ResultadoHerramienta(_error('Error en ${llamada.nombre}: $e'));
      }
    }
    final respuesta = await _ejecutarMapa(llamada);
    if (llamada.nombre == 'buscar_producto' && respuesta['productos'] is List) {
      final lista = (respuesta['productos'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ProductoEncontrado.fromMap)
          .toList();
      return ResultadoHerramienta(respuesta, encontrados: lista);
    }
    // Ubicaciones filtradas o pedidas para elegir: se pueden tocar.
    final paraElegir = llamada.args['para_elegir'] == true || '${llamada.args['para_elegir']}' == 'true';
    if (llamada.nombre == 'listar_ubicaciones' &&
        (respuesta['filtro'] != null || paraElegir) &&
        respuesta['ubicaciones'] is List) {
      return ResultadoHerramienta(respuesta, opciones: [
        for (final u in (respuesta['ubicaciones'] as List).whereType<Map>())
          OpcionElegible(
            titulo: '${u['nombre']}',
            detalle: u['almacen'] == null ? null : '${u['almacen']}',
            mensaje: 'Ubicación ${u['nombre']} (id ${u['id']})',
          ),
      ]);
    }
    final esQuickInfo = llamada.nombre == 'consultar_por_codigo_barras' ||
        llamada.nombre == 'consultar_por_id';
    if (!esQuickInfo || respuesta.containsKey('error')) {
      return ResultadoHerramienta(respuesta);
    }
    try {
      return ResultadoHerramienta(respuesta, info: InfoRapidaRemoteModel.fromResultMap(respuesta));
    } catch (_) {
      // Si no se puede tipar, el agente igual recibe la respuesta.
      return ResultadoHerramienta(respuesta);
    }
  }

  Future<Map<String, dynamic>> _ejecutarMapa(LlamadaHerramienta llamada) async {
    final a = llamada.args;
    try {
      switch (llamada.nombre) {
        case 'consultar_por_codigo_barras':
          final barcode = '${a['barcode'] ?? ''}'.trim();
          if (barcode.isEmpty) return _error('Falta el código de barras.');
          final r = await _quickInfo('transferencias/quickinfo', {'barcode': barcode});
          if (!r.containsKey('error')) return r;
          // El usuario pudo dar el nombre de la ubicación ("M0/Existencias/R02N04P06").
          return await _ubicacionPorNombre(barcode) ?? r;

        case 'consultar_por_id':
          final idProducto = _entero(a['id_product']);
          final idUbicacion = _entero(a['id_location']);
          if (idProducto == null && idUbicacion == null) {
            return _error('Falta id_product o id_location.');
          }
          return _quickInfo(
            'transferencias/quickinfo/id',
            idProducto != null
                ? {'id_product': '$idProducto'}
                : {'id_location': '$idUbicacion'},
          );

        case 'stock_de_producto':
          final id = _entero(a['product_id']);
          if (id == null) return _error('Falta product_id.');
          final r = await _api.postPicking(
            endpoint: 'product/stock_info',
            body: {
              'params': {'product_id': id},
            },
            isLoadinDialog: false,
            isunecodePath: true,
          );
          return _resultado(r);

        case 'buscar_producto':
          final texto = '${a['texto'] ?? ''}'.trim();
          if (texto.length < 2) return _error('Escribe al menos 2 letras para buscar.');
          return _buscarProducto(texto);

        case 'listar_ubicaciones':
          return _ubicaciones('${a['filtro'] ?? ''}'.trim());

        case 'resumen_productos':
          return _resumen.resumir(
            categoria: '${a['categoria'] ?? ''}'.trim(),
            ubicacion: '${a['ubicacion'] ?? ''}'.trim(),
          );

        case 'listar_novedades':
          return _novedades();

        case 'mis_bodegas':
          return _misBodegas();

        case 'listar_tipos_empaque':
          return _tiposEmpaque('${a['filtro'] ?? ''}'.trim());

        default:
          return _error('La app no conoce la herramienta ${llamada.nombre}.');
      }
    } on SocketException {
      return _error('Sin conexión con el servidor del WMS.');
    } catch (e) {
      return _error('Error al ejecutar ${llamada.nombre}: $e');
    }
  }

  /// Cambia nombre y/o código de barras de un producto. Pasos:
  /// permiso del usuario → datos actuales en Odoo → código no repetido →
  /// confirmación del usuario en la app → `update_product` con el resto de
  /// campos tal como están (el endpoint espera todos).
  Future<ResultadoHerramienta> _actualizarProducto(
    Map<String, dynamic> a,
    ConfirmarAccion? confirmar,
  ) async {
    final id = _entero(a['product_id']);
    final nombre = '${a['nombre'] ?? ''}'.trim();
    final barcode = '${a['codigo_barras'] ?? ''}'.trim();
    if (id == null) return ResultadoHerramienta(_error('Falta product_id.'));
    if (nombre.isEmpty && barcode.isEmpty) {
      return ResultadoHerramienta(_error('Indica el nombre o el código de barras nuevo.'));
    }
    if (confirmar == null) {
      return ResultadoHerramienta(_error('Esta pantalla no puede pedir confirmación.'));
    }

    // El permiso ya se revalidó con el perfil fresco en [ejecutar].
    final actualMap = await _quickInfo('transferencias/quickinfo/id', {'id_product': '$id'});
    if (actualMap.containsKey('error')) return ResultadoHerramienta(actualMap);
    final actual = InfoRapidaRemoteModel.fromResultMap(actualMap);
    if (actual is! ProductoInfo) {
      return ResultadoHerramienta(_error('No se encontró el producto $id.'));
    }

    final nombreNuevo = nombre.isNotEmpty && nombre != actual.nombre ? nombre : null;
    final barcodeNuevo = barcode.isNotEmpty && barcode != actual.codigoBarras ? barcode : null;
    if (nombreNuevo == null && barcodeNuevo == null) {
      return ResultadoHerramienta(_error('El producto ya tiene esos datos. No hay nada que cambiar.'));
    }

    if (barcodeNuevo != null) {
      final otro = await _quickInfo('transferencias/quickinfo', {'barcode': barcodeNuevo});
      if (!otro.containsKey('error')) {
        final usado = InfoRapidaRemoteModel.fromResultMap(otro);
        final quien = switch (usado) {
          ProductoInfo p => 'el producto "${p.nombre}"',
          UbicacionInfo u => 'la ubicación "${u.nombre}"',
          _ => 'otro registro',
        };
        return ResultadoHerramienta(
          _error('El código $barcodeNuevo ya lo usa $quien. No se cambió nada.'),
        );
      }
    }

    final ok = await confirmar(SolicitudConfirmacion(
      titulo: 'Confirmar cambio',
      subtitulo: actual.nombre,
      filas: [
        if (nombreNuevo != null) FilaConfirmacion('Nombre', nombreNuevo, antes: actual.nombre),
        if (barcodeNuevo != null)
          FilaConfirmacion(
            'Código de barras',
            barcodeNuevo,
            antes: actual.codigoBarras.isEmpty ? '(sin código)' : actual.codigoBarras,
          ),
      ],
    ));
    if (!ok) {
      return ResultadoHerramienta({
        'cancelado': true,
        'mensaje': 'El usuario canceló el cambio. No se modificó nada.',
      });
    }

    final r = await getIt<ActualizarProductoUseCase>()(ActualizarProductoParams(
      productId: id,
      name: nombreNuevo ?? actual.nombre,
      barcode: barcodeNuevo ?? actual.codigoBarras,
      defaultCode: actual.referencia,
      listPrice: formatCantidad(actual.precio),
      weight: formatCantidad(actual.peso),
      volume: formatCantidad(actual.volumen),
    ));
    return r.match(
      (f) => ResultadoHerramienta(_error('El WMS no aplicó el cambio: ${f.message}')),
      (p) => ResultadoHerramienta(
        {
          'actualizado': true,
          'producto': {'id': p.id, 'nombre': p.nombre, 'codigo_barras': p.codigoBarras},
          'antes': {'nombre': actual.nombre, 'codigo_barras': actual.codigoBarras},
        },
        info: p,
      ),
    );
  }

  /// Cambia nombre y/o código de barras de una ubicación. Pasos: permiso
  /// (ya revalidado en [ejecutar]) → datos actuales → nombre no repetido en
  /// la bodega → código no usado → confirmación → `update_location` (el
  /// endpoint espera nombre y código: el que no cambia va tal como está).
  Future<ResultadoHerramienta> _actualizarUbicacion(
    Map<String, dynamic> a,
    ConfirmarAccion? confirmar,
  ) async {
    final id = _entero(a['location_id']);
    // Solo el último tramo: Odoo arma la ruta con la ubicación padre.
    final nombre = '${a['nombre'] ?? ''}'.trim().split('/').last.trim();
    final barcode = '${a['codigo_barras'] ?? ''}'.trim();
    if (id == null) return ResultadoHerramienta(_error('Falta location_id.'));
    if (nombre.isEmpty && barcode.isEmpty) {
      return ResultadoHerramienta(_error('Indica el nombre o el código de barras nuevo.'));
    }
    if (confirmar == null) {
      return ResultadoHerramienta(_error('Esta pantalla no puede pedir confirmación.'));
    }

    final actualMap = await _quickInfo('transferencias/quickinfo/id', {'id_location': '$id'});
    if (actualMap.containsKey('error')) return ResultadoHerramienta(actualMap);
    final actual = InfoRapidaRemoteModel.fromResultMap(actualMap);
    if (actual is! UbicacionInfo) {
      return ResultadoHerramienta(_error('No se encontró la ubicación $id.'));
    }

    final nombreNuevo = nombre.isNotEmpty && nombre != actual.nombre ? nombre : null;
    final barcodeNuevo = barcode.isNotEmpty && barcode != actual.codigoBarras ? barcode : null;
    if (nombreNuevo == null && barcodeNuevo == null) {
      return ResultadoHerramienta(_error('La ubicación ya tiene esos datos. No hay nada que cambiar.'));
    }

    if (nombreNuevo != null) {
      final lista = await _listaUbicaciones();
      if (lista is! List<Map>) {
        return ResultadoHerramienta(_error('No se pudo validar que el nombre no exista. No se cambió nada.'));
      }
      final repetida = ubicacionConNombre(lista, id, nombreNuevo);
      if (repetida != null) {
        return ResultadoHerramienta(_error(
          'Ya existe la ubicación "$repetida" con el nombre $nombreNuevo en esa bodega. No se cambió nada.',
        ));
      }
    }

    if (barcodeNuevo != null) {
      final otro = await _quickInfo('transferencias/quickinfo', {'barcode': barcodeNuevo});
      if (!otro.containsKey('error')) {
        final usado = InfoRapidaRemoteModel.fromResultMap(otro);
        final quien = switch (usado) {
          ProductoInfo p => 'el producto "${p.nombre}"',
          UbicacionInfo u => 'la ubicación "${u.nombreCompleto ?? u.nombre}"',
          _ => 'otro registro',
        };
        return ResultadoHerramienta(
          _error('El código $barcodeNuevo ya lo usa $quien. No se cambió nada.'),
        );
      }
    }

    final conStock = actual.productos.isNotEmpty || (actual.numeroProductos ?? 0) > 0;
    final aviso = barcodeNuevo != null && conStock
        ? 'Tiene ${actual.numeroProductos ?? actual.productos.length} productos: reimprime la etiqueta con el código nuevo.'
        : null;

    final ok = await confirmar(SolicitudConfirmacion(
      titulo: 'Confirmar cambio de ubicación',
      subtitulo: actual.nombreCompleto ?? actual.nombre,
      filas: [
        if (nombreNuevo != null) FilaConfirmacion('Nombre', nombreNuevo, antes: actual.nombre),
        if (barcodeNuevo != null)
          FilaConfirmacion(
            'Código de barras',
            barcodeNuevo,
            antes: actual.codigoBarras.isEmpty ? '(sin código)' : actual.codigoBarras,
          ),
        if (aviso != null) FilaConfirmacion('Aviso', aviso),
      ],
    ));
    if (!ok) {
      return ResultadoHerramienta({
        'cancelado': true,
        'mensaje': 'El usuario canceló el cambio. No se modificó nada.',
      });
    }

    final r = await getIt<ActualizarUbicacionUseCase>()(ActualizarUbicacionParams(
      locationId: id,
      name: nombreNuevo ?? actual.nombre,
      barcode: barcodeNuevo ?? actual.codigoBarras,
    ));
    return r.match(
      (f) => ResultadoHerramienta(_error('El WMS no aplicó el cambio: ${f.message}')),
      (u) => ResultadoHerramienta(
        {
          'actualizado': true,
          'ubicacion': {'id': u.id, 'nombre': u.nombreCompleto ?? u.nombre, 'codigo_barras': u.codigoBarras},
          'antes': {'nombre': actual.nombre, 'codigo_barras': actual.codigoBarras},
          if (aviso != null) 'aviso': aviso,
        },
        info: u,
      ),
    );
  }

  /// Nombre completo de otra ubicación de la misma bodega que [idUbicacion]
  /// cuyo último tramo es [nombre] (sin importar mayúsculas), o null.
  /// [lista] son las filas de `/api/ubicaciones`.
  @visibleForTesting
  static String? ubicacionConNombre(List<Map> lista, int idUbicacion, String nombre) {
    final propia = lista.where((u) => _entero(u['id']) == idUbicacion).firstOrNull;
    final bodega = propia?['id_warehouse'];
    final buscado = nombre.trim().toLowerCase();
    for (final u in lista) {
      if (_entero(u['id']) == idUbicacion) continue;
      if (bodega != null && u['id_warehouse'] != bodega) continue;
      if (_ultimoTramo('${u['name'] ?? ''}') == buscado) return '${u['name']}';
    }
    return null;
  }

  /// Lotes que se pasan al agente y se muestran para tocar.
  static const int _maxLotes = 5;

  /// Producto para el inventario: ficha corta y, si maneja lote, sus lotes
  /// (los primeros [_maxLotes], o los que coincidan con `filtro`). Mismo
  /// endpoint de lotes que la pantalla de inventario.
  Future<ResultadoHerramienta> _lotesDeProducto(Map<String, dynamic> a) async {
    final id = _entero(a['product_id']);
    if (id == null) return ResultadoHerramienta(_error('Falta product_id.'));
    final filtro = '${a['filtro'] ?? ''}'.trim().toLowerCase();

    final prod = await _productoBasico(id);
    if (prod.containsKey('error')) return ResultadoHerramienta(prod);
    final nombre = '${prod['display_name']}';
    String? texto(dynamic v) => v is String && v.isNotEmpty ? v : null;
    final referencia = texto(prod['default_code']);
    final barcode = texto(prod['barcode']);
    final unidad = prod['uom_id'] is List && (prod['uom_id'] as List).length > 1
        ? '${prod['uom_id'][1]}'
        : null;
    final manejaLote = prod['tracking'] == 'lot';

    final datos = <String, dynamic>{
      'tipo': 'producto',
      'product_id': id,
      'producto': nombre,
      if (referencia != null) 'referencia': referencia,
      if (unidad != null) 'unidad': unidad,
      'maneja_lote': manejaLote,
    };
    FichaResumen ficha(String? etiqueta) => FichaResumen(
          tipo: TipoFicha.producto,
          titulo: nombre,
          lineas: [
            [if (referencia != null) 'Ref. $referencia', if (barcode != null) barcode].join(' · '),
            if (unidad != null) 'Unidad: $unidad',
          ].where((l) => l.isNotEmpty).toList(),
          etiqueta: etiqueta,
        );

    if (!manejaLote) {
      return ResultadoHerramienta(datos, ficha: ficha('Sin lote'));
    }

    final lotes = await _lotes(id);
    if (lotes == null) return ResultadoHerramienta(_error('No se pudieron consultar los lotes.'));
    String? vence(LoteProductoInventario l) {
      final v = l.expirationDate;
      return v is String && v.isNotEmpty ? v.split(' ').first : null;
    }

    final candidatos = filtro.isEmpty
        ? lotes
        : lotes.where((l) => (l.name ?? '').toLowerCase().contains(filtro)).toList();
    final visibles = candidatos.take(_maxLotes).toList();
    final total = lotes.length;
    return ResultadoHerramienta(
      {
        ...datos,
        'total_lotes': total,
        if (filtro.isNotEmpty) 'filtro': filtro,
        if (filtro.isNotEmpty) 'coinciden': candidatos.length,
        'lotes': [
          for (final l in visibles)
            {'id': l.id, 'nombre': l.name, if (vence(l) != null) 'vence': vence(l)},
        ],
        if (candidatos.length > _maxLotes)
          'nota': 'La app muestra $_maxLotes de ${candidatos.length}. Si el lote no está, '
              'pide su nombre y vuelve a llamar con filtro.',
        if (lotes.isEmpty)
          'nota': 'El producto no tiene lotes. Debe crearse desde la pantalla de inventario.',
      },
      ficha: ficha('Maneja lote · $total ${total == 1 ? 'lote' : 'lotes'}'),
      opciones: [
        for (final l in visibles)
          OpcionElegible(
            titulo: l.name ?? 'Lote ${l.id}',
            detalle: vence(l) == null ? null : 'Vence ${vence(l)}',
            mensaje: 'Lote ${l.name} (id ${l.id})',
          ),
      ],
    );
  }

  /// Código escaneado o escrito durante el inventario: dice si es ubicación
  /// o producto con una ficha corta (sin el detalle de Info Rápida). Si es
  /// producto, trae también sus lotes.
  Future<ResultadoHerramienta> _codigoConteo(Map<String, dynamic> a) async {
    final codigo = '${a['codigo'] ?? ''}'.trim();
    if (codigo.isEmpty) return ResultadoHerramienta(_error('Falta el código.'));

    var r = await _quickInfo('transferencias/quickinfo', {'barcode': codigo});
    if (r.containsKey('error')) r = await _ubicacionPorNombre(codigo) ?? r;
    if (r.containsKey('error')) return ResultadoHerramienta(r);

    final info = InfoRapidaRemoteModel.fromResultMap(r);
    return switch (info) {
      ProductoInfo p => _lotesDeProducto({'product_id': p.id}),
      UbicacionInfo u => Future.value(ResultadoHerramienta(
          {
            'tipo': 'ubicacion',
            'location_id': u.id,
            'ubicacion': u.nombreCompleto ?? u.nombre,
          },
          ficha: FichaResumen(
            tipo: TipoFicha.ubicacion,
            titulo: u.nombreCompleto ?? u.nombre,
            lineas: [if (u.nombreAlmacen != null) u.nombreAlmacen!],
          ),
        )),
      _ => Future.value(ResultadoHerramienta(_error('El código $codigo no es un producto ni una ubicación.'))),
    };
  }

  /// Registra la cantidad contada de un producto en una ubicación, con
  /// `quant_post` vía el caso de uso del inventario (encola si no hay red).
  /// Valida ubicación, producto y lote contra Odoo y pide confirmación.
  Future<ResultadoHerramienta> _registrarConteo(
    Map<String, dynamic> a,
    ConfirmarAccion? confirmar,
  ) async {
    final ubicacionId = _entero(a['location_id']);
    final productoId = _entero(a['product_id']);
    final loteId = _entero(a['lot_id']);
    final cantidad = a['cantidad'] is num
        ? (a['cantidad'] as num).toDouble()
        : double.tryParse('${a['cantidad'] ?? ''}'.replaceAll(',', '.'));
    if (ubicacionId == null || productoId == null) {
      return ResultadoHerramienta(_error('Faltan location_id o product_id.'));
    }
    if (cantidad == null || cantidad < 0) {
      return ResultadoHerramienta(_error('La cantidad debe ser un número mayor o igual a 0.'));
    }
    if (confirmar == null) {
      return ResultadoHerramienta(_error('Esta pantalla no puede pedir confirmación.'));
    }

    final ubiMap = await _quickInfo('transferencias/quickinfo/id', {'id_location': '$ubicacionId'});
    if (ubiMap.containsKey('error')) return ResultadoHerramienta(ubiMap);
    final ubicacion = InfoRapidaRemoteModel.fromResultMap(ubiMap);
    if (ubicacion is! UbicacionInfo) {
      return ResultadoHerramienta(_error('No se encontró la ubicación $ubicacionId.'));
    }

    final prod = await _productoBasico(productoId);
    if (prod.containsKey('error')) return ResultadoHerramienta(prod);
    final nombreProducto = '${prod['display_name']}';
    final unidad = prod['uom_id'] is List && (prod['uom_id'] as List).length > 1
        ? '${prod['uom_id'][1]}'
        : '';

    String? nombreLote;
    if (prod['tracking'] == 'lot') {
      if (loteId == null || loteId == 0) {
        return ResultadoHerramienta(_error('El producto maneja lote: falta elegir el lote.'));
      }
      final lotes = await _lotes(productoId);
      if (lotes == null) return ResultadoHerramienta(_error('No se pudieron consultar los lotes.'));
      final lote = lotes.where((l) => l.id == loteId).firstOrNull;
      if (lote == null) {
        return ResultadoHerramienta(_error('El lote $loteId no es de este producto.'));
      }
      nombreLote = lote.name ?? '$loteId';
    }

    final cantidadTxt = '${formatCantidad(cantidad)}${unidad.isEmpty ? '' : ' $unidad'}';
    final ok = await confirmar(SolicitudConfirmacion(
      titulo: 'Confirmar conteo',
      filas: [
        FilaConfirmacion('Ubicación', ubicacion.nombre),
        FilaConfirmacion('Producto', nombreProducto),
        if (nombreLote != null) FilaConfirmacion('Lote', nombreLote),
        FilaConfirmacion('Cantidad contada', cantidadTxt),
      ],
    ));
    if (!ok) {
      return ResultadoHerramienta({
        'cancelado': true,
        'mensaje': 'El usuario canceló el conteo. No se envió nada.',
      });
    }

    final r = await getIt<EnviarProductoInventario>()(EnviarProductoInventarioParams(
      locationId: ubicacionId,
      productId: productoId,
      lotId: nombreLote == null ? 0 : loteId,
      quantity: cantidad,
    ));
    final resumen = {
      'ubicacion': ubicacion.nombre,
      'producto': nombreProducto,
      if (nombreLote != null) 'lote': nombreLote,
      'cantidad': cantidad,
      if (unidad.isNotEmpty) 'unidad': unidad,
    };
    return ResultadoHerramienta(r.match(
      (f) => _error('El WMS no registró el conteo: ${f.message}'),
      (res) => switch (res.status) {
        'success' => {'registrado': true, ...resumen},
        'enqueued' => {
            'registrado': true,
            'en_cola': true,
            'mensaje': 'Sin conexión: el conteo quedó en cola y se enviará al volver la red.',
            ...resumen,
          },
        _ => _error('El WMS no registró el conteo: ${res.message ?? res.status ?? 'sin detalle'}'),
      },
    ));
  }

  /// Nombre, rastreo (lote) y unidad de un producto, con `search_read`.
  Future<Map<String, dynamic>> _productoBasico(int id) async {
    final r = await _api.postPicking(
      endpoint: 'web/dataset/call_kw/product.product/search_read',
      body: {
        'jsonrpc': '2.0',
        'method': 'call',
        'params': {
          'model': 'product.product',
          'method': 'search_read',
          'args': [
            [
              ['id', '=', id],
            ],
          ],
          'kwargs': {
            'fields': ['display_name', 'tracking', 'uom_id', 'default_code', 'barcode'],
            'limit': 1,
          },
        },
      },
      isLoadinDialog: false,
      isunecodePath: false,
    );
    final res = _resultado(r);
    if (res.containsKey('error')) return res;
    final lista = res['result'];
    if (lista is! List || lista.isEmpty || lista.first is! Map) {
      return _error('No se encontró el producto $id.');
    }
    return Map<String, dynamic>.from(lista.first as Map);
  }

  Future<List<LoteProductoInventario>?> _lotes(int productId) async {
    final r = await getIt<GetLotesProducto>()(GetLotesProductoParams(productId: productId));
    return r.match((_) => null, (l) => l);
  }

  Future<Map<String, dynamic>> _quickInfo(
    String endpoint,
    Map<String, dynamic> params,
  ) async {
    final r = await _api.getInfo(
      endpoint: endpoint,
      body: {
        'params': {
          ...params,
          'device_id': await PrefUtils.getDeviceIdPDA(),
          'version_app': (await PackageInfo.fromPlatform()).version,
        },
      },
      isLoadinDialog: false,
    );
    return _resultado(r);
  }

  /// Tope de productos que devuelve una búsqueda.
  static const int _maxBusqueda = 10;

  /// Busca productos por nombre, referencia o código de barras con el
  /// `search_read` estándar de Odoo (misma sesión y permisos del usuario).
  /// Cada palabra debe aparecer en alguno de los tres campos.
  Future<Map<String, dynamic>> _buscarProducto(String texto) async {
    final palabras = texto.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(5);
    final dominio = <dynamic>[
      for (final w in palabras) ...[
        '|', '|',
        ['name', 'ilike', w],
        ['default_code', 'ilike', w],
        ['barcode', 'ilike', w],
      ],
    ];

    final r = await _api.postPicking(
      endpoint: 'web/dataset/call_kw/product.product/search_read',
      body: {
        'jsonrpc': '2.0',
        'method': 'call',
        'params': {
          'model': 'product.product',
          'method': 'search_read',
          'args': [dominio],
          'kwargs': {
            'fields': ['id', 'display_name', 'default_code', 'barcode', 'qty_available', 'uom_id'],
            'limit': _maxBusqueda + 1,
            'order': 'name asc',
          },
        },
      },
      isLoadinDialog: false,
      isunecodePath: false,
    );
    final res = _resultado(r);
    if (res.containsKey('error')) return res;

    final lista = (res['result'] as List? ?? const []).whereType<Map>().toList();
    String? noVacio(dynamic v) => v is String && v.isNotEmpty ? v : null;
    return {
      'busqueda': texto,
      'encontrados': lista.length > _maxBusqueda ? 'más de $_maxBusqueda' : lista.length,
      'productos': [
        for (final p in lista.take(_maxBusqueda))
          {
            'id': p['id'],
            'nombre': p['display_name'],
            'referencia': noVacio(p['default_code']),
            'codigo_barras': noVacio(p['barcode']),
            'cantidad_disponible': p['qty_available'],
            'unidad': p['uom_id'] is List && (p['uom_id'] as List).length > 1 ? p['uom_id'][1] : null,
          },
      ],
      if (lista.length > _maxBusqueda)
        'nota': 'Hay más de $_maxBusqueda resultados. Pide al usuario un dato más preciso.',
    };
  }

  /// Bodegas asignadas al usuario según `/api/configurations`
  /// (`allowed_warehouses`), consultado en vivo.
  Future<Map<String, dynamic>> _misBodegas() async {
    final r = await _api.get(endpoint: 'configurations', isunecodePath: true, isLoadinDialog: false);
    if (ApiRequestService.isClientNetworkError(r)) return _error('Sin conexión con el servidor del WMS.');
    return misBodegasDe(_resultado(r));
  }

  /// Las 3 ubicaciones más cercanas (por nombre) a donde está el usuario
  /// que tienen disponible del producto, en la misma bodega.
  Future<ResultadoHerramienta> _masCercana(Map<String, dynamic> a) async {
    final texto = '${a['ubicacion'] ?? ''}'.trim();
    final productId = _entero(a['product_id']);
    if (texto.isEmpty || productId == null) {
      return ResultadoHerramienta(_error('Faltan la ubicación actual y el product_id.'));
    }
    final lista = await _listaUbicaciones();
    if (lista is! List<Map>) return ResultadoHerramienta(lista as Map<String, dynamic>);
    final hallado = lista.where((u) => _coincideUbicacion(u, texto)).toList();
    if (hallado.isEmpty) return ResultadoHerramienta(_error('No encontré la ubicación "$texto" entre tus ubicaciones.'));
    if (hallado.length > 1) {
      return ResultadoHerramienta({
        'error': 'Hay varias ubicaciones con ese nombre. Pide al usuario cuál es.',
        'opciones': [for (final u in hallado.take(5)) u['name']],
      });
    }
    final origen = hallado.first;
    final nombreOrigen = '${origen['name'] ?? texto}';
    final almacen = _entero(origen['id_warehouse']);

    final m = await _quickInfo('transferencias/quickinfo/id', {'id_product': '$productId'});
    if (m.containsKey('error')) return ResultadoHerramienta(m);
    final info = InfoRapidaRemoteModel.fromResultMap(m);
    if (info is! ProductoInfo) return ResultadoHerramienta(_error('No se encontró el producto $productId.'));

    final orden = UbicacionCercana.ordenar(nombreOrigen, almacen, info.ubicaciones);
    final top = orden.take(3).toList();
    String cant(double v, String? un) => '${formatCantidad(v)}${un == null ? '' : ' $un'}';
    Map<String, dynamic> fila(CandidataCercana c) => {
          'ubicacion': c.nombre,
          'disponible': cant(c.disponible, c.unidad),
          if (c.id == _entero(origen['id'])) 'es_la_actual': true,
          'lotes': [
            for (final l in c.lineas)
              if (l.lote != null) {'lote': l.lote, 'disponible': cant(l.cantidadMano, l.unidadMedida), if (l.fechaCaducidad != null) 'vence': l.fechaCaducidad},
          ],
        };

    final respuesta = <String, dynamic>{
      'producto': info.nombre,
      'ubicacion_actual': nombreOrigen,
      if (origen['warehouse_name'] != null) 'bodega': origen['warehouse_name'],
      'total_con_disponible': orden.length,
      'mas_cercanas': [for (final c in top) fila(c)],
    };
    if (orden.isEmpty) {
      final otras = {
        for (final c in UbicacionCercana.ordenar(nombreOrigen, null, info.ubicaciones))
          '${lista.firstWhere((u) => _entero(u['id']) == c.id, orElse: () => const {})['warehouse_name'] ?? 'otra bodega'}',
      };
      respuesta['nota'] = otras.isEmpty
          ? 'El producto no tiene disponible en ninguna ubicación.'
          : 'No hay disponible en esta bodega. Sí hay en: ${otras.join(', ')}.';
    }
    final ficha = top.isEmpty
        ? null
        : FichaResumen(
            tipo: TipoFicha.ubicacion,
            titulo: 'Más cercanas a ${nombreOrigen.split('/').last}',
            lineas: [info.nombre],
            items: [
              for (final c in top)
                ItemDetalle(
                  c.nombre,
                  [
                    for (final l in c.lineas)
                      if (l.lote != null)
                        'Lote ${l.lote}${l.fechaCaducidad == null ? '' : ' · vence ${l.fechaCaducidad!.split(' ').first}'}',
                  ],
                  cantidad: cant(c.disponible, c.unidad),
                ),
            ],
          );
    return ResultadoHerramienta(respuesta, ficha: ficha);
  }

  /// Permisos del usuario (`/api/configurations`), con las secciones de la
  /// pantalla de permisos. [args] puede traer `modulo`.
  Future<ResultadoHerramienta> _misPermisos(Map<String, dynamic> args) async {
    final (perfil, error) = await _pedirPerfil();
    if (perfil == null) return ResultadoHerramienta(_error(error!));
    return misPermisosDe(perfil, '${args['modulo'] ?? ''}');
  }

  /// Busca un documento pendiente por consecutivo WMS, origen o tercero en
  /// el listado del tipo pedido y devuelve su estado y avance.
  Future<ResultadoHerramienta> _consultarDocumento(Map<String, dynamic> a) async {
    final clave = '${a['tipo'] ?? ''}'.trim();
    final busqueda = '${a['busqueda'] ?? ''}'.trim();
    final tipo = DocumentosOperacion.tipos[clave];
    if (tipo == null) {
      return ResultadoHerramienta(_error(
        'Tipo de documento desconocido. Usa uno de: ${DocumentosOperacion.tipos.keys.join(', ')}.',
      ));
    }
    if (busqueda.isEmpty) {
      return ResultadoHerramienta(_error('Indica el consecutivo WMS, el origen o el tercero.'));
    }
    final motivo = DocumentosOperacion.bloqueo(tipo, await PrefUtils.getUserRol());
    if (motivo != null) return ResultadoHerramienta(_error(motivo));

    final (docs, error) = await _listadoDocumentos(tipo);
    if (docs == null) return ResultadoHerramienta(_error(error!));
    return documentoEncontrado(clave, docs, busqueda);
  }

  /// Pedidos pendientes de un cliente. Sin módulo, la app muestra botones
  /// para elegir picking por pedido, packing por pedido o expedición.
  Future<ResultadoHerramienta> _pedidosDeCliente(Map<String, dynamic> a) async {
    final cliente = '${a['cliente'] ?? ''}'.trim();
    if (cliente.isEmpty) return ResultadoHerramienta(_error('Indica el nombre del cliente.'));
    final rol = await PrefUtils.getUserRol();
    var modulo = '${a['modulo'] ?? ''}'.trim();
    if (modulo.isEmpty) {
      final botones = PedidosCliente.botonesModulo(cliente, rol);
      if (botones.isEmpty) {
        return ResultadoHerramienta(_error(
          'El usuario no tiene acceso a picking, packing ni expedición (su rol es ${rol.isEmpty ? 'sin rol' : rol}). Se habilita en el WMS.',
        ));
      }
      if (botones.length > 1) {
        return ResultadoHerramienta(
          {
            'necesita_modulo': true,
            'cliente': cliente,
            'modulos': [for (final b in botones) b.titulo],
            'nota': 'La app muestra un botón por módulo; pide al usuario que elija.',
          },
          opciones: botones,
        );
      }
      modulo = PedidosCliente.modulos.firstWhere((m) => DocumentosOperacion.tipos[m]!.nombre == botones.single.titulo);
    }
    if (!PedidosCliente.modulos.contains(modulo)) {
      return ResultadoHerramienta(_error('Módulo desconocido. Usa uno de: ${PedidosCliente.modulos.join(', ')}.'));
    }
    final tipo = DocumentosOperacion.tipos[modulo]!;
    final motivo = DocumentosOperacion.bloqueo(tipo, rol);
    if (motivo != null) return ResultadoHerramienta(_error(motivo));
    final (docs, error) = await _listadoDocumentos(tipo);
    if (docs == null) return ResultadoHerramienta(_error(error!));
    final pagina = _entero(a['pagina']) ?? 1;
    final r = PedidosCliente.pagina(modulo, cliente, docs, pagina: pagina);
    return ResultadoHerramienta(r.respuesta, opciones: r.opciones);
  }

  /// Documentos por responsable (míos, sin asignar o de otro usuario): de un
  /// tipo, de una operación (botones si tiene varias modalidades) o el
  /// resumen de todas las operaciones que el rol puede abrir.
  Future<ResultadoHerramienta> _documentosAsignados(Map<String, dynamic> a) async {
    final filtro = DocumentosAsignados.filtroDe('${a['filtro'] ?? ''}');
    final usuario = '${a['usuario'] ?? ''}'.trim();
    if (filtro == FiltroResponsable.usuario && usuario.isEmpty) {
      return ResultadoHerramienta(_error('Indica el nombre del usuario.'));
    }
    final rol = await PrefUtils.getUserRol();
    final usuarioId = await PrefUtils.getUserId();
    bool permitido(String t) => DocumentosOperacion.bloqueo(DocumentosOperacion.tipos[t]!, rol) == null;

    var tipo = '${a['tipo'] ?? ''}'.trim();
    final operacion = '${a['operacion'] ?? ''}'.trim();
    if (tipo.isEmpty && operacion.isNotEmpty) {
      final modalidades = DocumentosAsignados.operaciones[operacion];
      if (modalidades == null) {
        return ResultadoHerramienta(_error('Operación desconocida. Usa una de: ${DocumentosAsignados.operaciones.keys.join(', ')}.'));
      }
      final propias = modalidades.where(permitido).toList();
      if (propias.isEmpty) {
        return ResultadoHerramienta(_error(DocumentosOperacion.bloqueo(DocumentosOperacion.tipos[modalidades.first]!, rol)!));
      }
      if (propias.length > 1) {
        return ResultadoHerramienta(
          {
            'necesita_modalidad': true,
            'operacion': operacion,
            'modalidades': [for (final t in propias) DocumentosOperacion.tipos[t]!.nombre],
            'nota': 'La app muestra un botón por modalidad; pide al usuario que elija.',
          },
          opciones: DocumentosAsignados.botones(propias, filtro, usuario),
        );
      }
      tipo = propias.single;
    }

    if (tipo.isNotEmpty) {
      if (!DocumentosAsignados.tipos.contains(tipo)) {
        return ResultadoHerramienta(_error('Tipo sin responsable o desconocido. Usa uno de: ${DocumentosAsignados.tipos.join(', ')}.'));
      }
      final motivo = DocumentosOperacion.bloqueo(DocumentosOperacion.tipos[tipo]!, rol);
      if (motivo != null) return ResultadoHerramienta(_error(motivo));
      final (docs, error) = await _listadoDocumentos(DocumentosOperacion.tipos[tipo]!);
      if (docs == null) return ResultadoHerramienta(_error(error!));
      final hallados = DocumentosAsignados.filtrar(docs, filtro, usuarioId: usuarioId, usuario: usuario);
      final r = DocumentosAsignados.pagina(tipo, hallados, filtro,
          usuario: usuario, pagina: _entero(a['pagina']) ?? 1, totalPendientes: docs.length);
      return ResultadoHerramienta(r.respuesta, opciones: r.opciones);
    }

    // Resumen de todas las operaciones del rol.
    final tipos = DocumentosAsignados.tipos.where(permitido).toList();
    if (tipos.isEmpty) return ResultadoHerramienta(_error('El usuario no tiene acceso a ninguna operación. Se habilita en el WMS.'));
    final conteos = <String, int>{};
    final errores = <String, String>{};
    await Future.wait([
      for (final t in tipos)
        _listadoDocumentos(DocumentosOperacion.tipos[t]!).then((res) {
          final (docs, error) = res;
          if (docs == null) {
            errores[t] = error!;
          } else {
            conteos[t] = DocumentosAsignados.filtrar(docs, filtro, usuarioId: usuarioId, usuario: usuario).length;
          }
        }),
    ]);
    final orden = {for (final t in tipos) t: conteos[t]}..removeWhere((_, v) => v == null);
    final r = DocumentosAsignados.resumen(orden.cast<String, int>(), errores, filtro, usuario);
    return ResultadoHerramienta(r.respuesta, opciones: r.opciones);
  }

  /// Busca y filtra documentos pendientes de una operación: con modalidad,
  /// la lista con avance; sin ella, cuántos cumplen en cada modalidad del rol.
  Future<ResultadoHerramienta> _buscarDocumentos(Map<String, dynamic> a) async {
    final rol = await PrefUtils.getUserRol();
    final usuarioId = await PrefUtils.getUserId();
    var tipo = '${a['modalidad'] ?? ''}'.trim();
    final operacion = '${a['operacion'] ?? ''}'.trim().isNotEmpty
        ? '${a['operacion']}'.trim()
        : (FiltroDocumentos.operacionDe(tipo) ?? '');
    final op = FiltroDocumentos.operaciones[operacion];
    if (op == null) {
      return ResultadoHerramienta(_error('Indica la operación: ${FiltroDocumentos.operaciones.keys.join(', ')}.'));
    }
    if (tipo.isNotEmpty && !op.modalidades.contains(tipo)) {
      return ResultadoHerramienta(_error('Modalidad desconocida para $operacion. Usa una de: ${op.modalidades.join(', ')}.'));
    }
    final permitidas = op.modalidades.where((m) => DocumentosOperacion.bloqueo(DocumentosOperacion.tipos[m]!, rol) == null).toList();
    if (permitidas.isEmpty) {
      return ResultadoHerramienta(_error(DocumentosOperacion.bloqueo(DocumentosOperacion.tipos[op.modalidades.first]!, rol)!));
    }
    if (tipo.isEmpty && permitidas.length == 1) tipo = permitidas.single;
    if (tipo.isNotEmpty) {
      final t = DocumentosOperacion.tipos[tipo]!;
      final motivo = DocumentosOperacion.bloqueo(t, rol);
      if (motivo != null) return ResultadoHerramienta(_error(motivo));
      final (docs, error) = await _listadoDocumentos(t);
      if (docs == null) return ResultadoHerramienta(_error(error!));
      final hallados = FiltroDocumentos.sinResponsable.contains(tipo) && FiltroDocumentos.conFiltroResponsable(a)
          ? <Map<String, dynamic>>[]
          : FiltroDocumentos.filtrar(tipo, docs, a, usuarioId);
      final r = FiltroDocumentos.pagina(tipo, hallados, a, totalPendientes: docs.length);
      return ResultadoHerramienta(r.respuesta, opciones: r.opciones);
    }
    final omitidas = FiltroDocumentos.conFiltroResponsable(a)
        ? permitidas.where(FiltroDocumentos.sinResponsable.contains).toList()
        : <String>[];
    final consultar = permitidas.where((m) => !omitidas.contains(m)).toList();
    final errores = <String, String>{};
    final hallados = <String, List<Map<String, dynamic>>>{};
    await Future.wait([
      for (final m in consultar)
        _listadoDocumentos(DocumentosOperacion.tipos[m]!).then((res) {
          final (docs, error) = res;
          if (docs == null) {
            errores[m] = error!;
          } else {
            hallados[m] = FiltroDocumentos.filtrar(m, docs, a, usuarioId);
          }
        }),
    ]);
    final conteos = {for (final m in consultar) if (hallados[m] != null) m: hallados[m]!.length};
    // Si solo una modalidad tiene resultados, muestra su lista directo.
    final conDatos = conteos.entries.where((e) => e.value > 0).toList();
    if (conDatos.length == 1 && errores.isEmpty) {
      final m = conDatos.single.key;
      final r = FiltroDocumentos.pagina(m, hallados[m]!, a, totalPendientes: hallados[m]!.length);
      return ResultadoHerramienta(r.respuesta, opciones: r.opciones);
    }
    final r = FiltroDocumentos.resumen(operacion, conteos, errores, a, omitidas: omitidas);
    return ResultadoHerramienta(r.respuesta, opciones: r.opciones);
  }

  /// Listado de pendientes de un tipo de documento, o el motivo del fallo.
  Future<(List<Map<String, dynamic>>?, String?)> _listadoDocumentos(TipoDocumento tipo) async {
    final r = switch (tipo.llamada) {
      LlamadaListado.getValidation =>
        await _api.getValidation(endpoint: tipo.endpoint, isunecodePath: true, isLoadinDialog: false),
      LlamadaListado.getApi =>
        await _api.get(endpoint: tipo.endpoint, isunecodePath: false, isLoadinDialog: false),
      LlamadaListado.postParams =>
        await _api.postPacking(endpoint: tipo.endpoint, body: const {'params': {}}, isLoadinDialog: false),
      LlamadaListado.postJsonRpc => await _api.postPacking(
          endpoint: tipo.endpoint,
          body: const {'jsonrpc': '2.0', 'method': 'call', 'params': {}},
          isLoadinDialog: false,
        ),
    };
    if (ApiRequestService.isClientNetworkError(r)) {
      return (null, 'Sin conexión con el servidor del WMS.');
    }
    if (r.statusCode >= 400) return (null, 'El WMS respondió ${r.statusCode}.');
    final json = jsonDecode(utf8.decode(r.bodyBytes));
    if (json is Map && json['error'] is Map) {
      final err = json['error'] as Map;
      return (null, err['code'] == 100
          ? 'La sesión del WMS expiró. El usuario debe volver a iniciar sesión.'
          : '${err['message'] ?? 'Error del WMS'}');
    }
    final res = json is Map ? json['result'] : null;
    if (res is Map && res['status'] != null && res['status'] != 'success') {
      return (null, '${res['message'] ?? 'El WMS no devolvió el listado.'}');
    }
    if (res is Map && res['code'] != null && res['code'] != 200) {
      return (null, '${res['msg'] ?? 'El WMS no devolvió el listado.'}');
    }
    return (DocumentosOperacion.documentosDe(json), null);
  }

  /// Botones para que el usuario elija (modalidad, sí/no, cuál de varios).
  /// Tocar uno envía su texto como si lo hubiera escrito.
  static ResultadoHerramienta elegirOpcion(Map<String, dynamic> a) {
    final opciones = <OpcionElegible>[];
    for (final o in (a['opciones'] is List ? a['opciones'] as List : const [])) {
      final texto = (o is Map ? '${o['texto'] ?? ''}' : '$o').trim();
      if (texto.isEmpty || opciones.length >= 8) continue;
      final detalle = o is Map && o['detalle'] != null ? '${o['detalle']}'.trim() : null;
      opciones.add(OpcionElegible(
        titulo: texto,
        detalle: detalle == null || detalle.isEmpty ? null : detalle,
        mensaje: texto,
        tipo: TipoOpcion.modulo,
      ));
    }
    if (opciones.length < 2) return ResultadoHerramienta(_error('Da al menos 2 opciones.'));
    return ResultadoHerramienta(
      {
        'mostradas': opciones.length,
        'nota': 'La app muestra un botón por opción. Escribe solo la pregunta en una frase, sin listar ni numerar las opciones.',
      },
      opciones: opciones,
    );
  }

  /// Las mismas descargas de la pantalla de usuario (productos, ubicaciones,
  /// novedades, terceros y tipos de empaque), siempre con confirmación. El
  /// avance se ve en la línea de estado del chat.
  Future<ResultadoHerramienta> _descargarDatos(
    Map<String, dynamic> a,
    ConfirmarAccion? confirmar,
    void Function(String estado)? onEstado,
  ) async {
    final que = '${a['que'] ?? ''}'.trim();
    final d = DescargaDatos.de(que, completa: a['completa'] == true);
    if (d == null) return ResultadoHerramienta(_error('Indica qué descargar: ${DescargaDatos.tipos.keys.join(', ')}.'));
    if (confirmar == null) return ResultadoHerramienta(_error('No se pudo pedir la confirmación. No se descargó nada.'));
    if (!await confirmar(d.solicitud())) {
      return ResultadoHerramienta({'cancelado': true, 'que': d.nombre});
    }
    onEstado?.call('Descargando ${d.nombre}…');
    try {
      final cantidad = switch (que) {
        'productos' => await _descargarProductos(d.completa, onEstado),
        'ubicaciones' => (await getIt<GetUserLocations>()(GetUserLocationsParams(completa: d.completa)))
            .fold((f) => throw ErrorDescarga(f.message), (n) => n),
        'novedades' => await (await getIt<GetUserNovelties>()(NoParams()))
            .fold((f) => throw ErrorDescarga(f.message), (_) => DataBaseSqlite().getNovedadesCount()),
        'terceros' => (await TercerosDownloadService().download()).length,
        _ => (await getIt<GetPackagingTypesUseCase>()()).fold((e) => throw ErrorDescarga('$e'), (l) => l.length),
      };
      return ResultadoHerramienta({
        'descargado': true,
        'que': d.nombre,
        'cantidad': cantidad,
        if (d.conModo) 'modo': d.completa ? 'completa' : 'solo cambios',
      });
    } on ErrorDescarga catch (e) {
      return ResultadoHerramienta(_error('No se pudo descargar ${d.nombre}: ${e.mensaje}'));
    } on TercerosDownloadException catch (e) {
      return ResultadoHerramienta(_error('No se pudo descargar terceros: ${e.message}'));
    } catch (e) {
      return ResultadoHerramienta(_error('No se pudo descargar ${d.nombre}: $e'));
    }
  }

  Future<int> _descargarProductos(bool completa, void Function(String)? onEstado) async {
    final service = ProductosSyncService.instance;
    void avance() {
      final p = service.progress;
      if (p != null) onEstado?.call(p.label.replaceAll('\n', ' · '));
    }

    service.addListener(avance);
    try {
      return switch (await service.download(completa: completa)) {
        ProductosSyncSuccess(:final count) => count,
        ProductosSyncSessionExpired() => throw ErrorDescarga('la sesión del WMS expiró; vuelve a iniciar sesión.'),
        ProductosSyncFailure(:final message) => throw ErrorDescarga(message),
        ProductosSyncAlreadyRunning() => throw ErrorDescarga('ya hay una descarga de productos en curso.'),
      };
    } finally {
      service.removeListener(avance);
    }
  }

  /// Abre la pantalla del módulo con el documento cargado. La registra el
  /// overlay del asistente (tiene el navigator); cierra el chat.
  static void Function(String tipo, String documento)? abrirEnPantalla;

  /// Busca el documento pendiente y abre su pantalla. Si es de otro usuario
  /// no la abre; si no tiene responsable o no ha iniciado, la pantalla lo
  /// pregunta con sus diálogos (igual que al tocarlo en la lista).
  Future<ResultadoHerramienta> _abrirDocumento(Map<String, dynamic> a) async {
    final clave = '${a['tipo'] ?? ''}'.trim();
    final busqueda = '${a['busqueda'] ?? ''}'.trim();
    final tipo = DocumentosOperacion.tipos[clave];
    if (tipo == null || !DocumentosAsignados.tipos.contains(clave)) {
      return ResultadoHerramienta(_error('Ese tipo no se puede abrir desde el asistente. Usa uno de: ${DocumentosAsignados.tipos.join(', ')}.'));
    }
    if (busqueda.isEmpty) return ResultadoHerramienta(_error('Indica el consecutivo WMS, el origen o el tercero.'));
    final motivo = DocumentosOperacion.bloqueo(tipo, await PrefUtils.getUserRol());
    if (motivo != null) return ResultadoHerramienta(_error(motivo));
    final abrir = abrirEnPantalla;
    if (abrir == null) return ResultadoHerramienta(_error('No se puede abrir la pantalla en este momento.'));

    final (docs, error) = await _listadoDocumentos(tipo);
    if (docs == null) return ResultadoHerramienta(_error(error!));
    final hallados = DocumentosOperacion.buscar(docs, busqueda);
    if (hallados.length != 1) {
      final r = documentoEncontrado(clave, docs, busqueda);
      return ResultadoHerramienta(
        {...r.respuesta, 'nota': hallados.isEmpty ? r.respuesta['nota'] : 'Hay varios; pide que elija cuál abrir.'},
        opciones: [
          for (final o in r.opciones)
            OpcionElegible(titulo: o.titulo, detalle: o.detalle, mensaje: 'Abre el documento ${o.titulo} (${tipo.nombre})', tipo: TipoOpcion.abrir),
        ],
      );
    }
    final d = hallados.single;
    final nombre = DocumentosOperacion.resumen(clave, d)['documento'] as String;
    final responsable = DocumentosAsignados.responsableId(d);
    if (responsable != null && responsable != await PrefUtils.getUserId()) {
      final quien = DocumentosAsignados.responsableNombre(d) ?? 'otro usuario';
      return ResultadoHerramienta({
        'bloqueado': true,
        'documento': nombre,
        'responsable': quien,
        'nota': 'El documento tiene como responsable a $quien; no se abrió.',
      });
    }
    abrir(clave, nombre);
    return ResultadoHerramienta({
      'abierto': true,
      'documento': nombre,
      'tipo': tipo.nombre,
      'nota': responsable == null
          ? 'Se abrió la pantalla y se cerró el chat. Como no tiene responsable, la pantalla pregunta si quiere asignarse.'
          : 'Se abrió la pantalla con el documento y se cerró el chat.',
    });
  }

  /// Abre la lista de impresoras de la app para un documento (stock.picking).
  /// La registra el overlay del asistente, que tiene el navigator.
  static Future<void> Function(int id, int bodegaId)? imprimirDocumento;

  /// Termina una recepción individual pendiente, con las mismas opciones del
  /// diálogo "Confirmar Recepcion" de la app (backorder, imprimir, lote vencido).
  Future<ResultadoHerramienta> _terminarRecepcion(Map<String, dynamic> a, ConfirmarAccion? confirmar) async {
    final busqueda = '${a['busqueda'] ?? ''}'.trim();
    if (busqueda.isEmpty) {
      return ResultadoHerramienta(_error('Indica el consecutivo WMS, el origen o el proveedor de la recepción.'));
    }
    if (confirmar == null) {
      return ResultadoHerramienta(_error('No se puede pedir la confirmación del usuario. No se terminó nada.'));
    }
    final tipo = DocumentosOperacion.tipos['recepcion_individual']!;
    final (docs, error) = await _listadoDocumentos(tipo);
    if (docs == null) return ResultadoHerramienta(_error(error!));
    final hallados = DocumentosOperacion.buscar(docs, busqueda);
    if (hallados.isEmpty) {
      return ResultadoHerramienta({
        'encontrados': 0,
        'nota': 'No está entre las recepciones individuales pendientes asignables a este usuario.',
      });
    }
    if (hallados.length > 1) {
      final lista = hallados.take(10).map((d) => DocumentosOperacion.resumen('recepcion_individual', d)).toList();
      return ResultadoHerramienta(
        {
          'encontrados': hallados.length,
          'documentos': [for (final d in lista) {'documento': d['documento'], 'origen': d['origen'], 'tercero': d['tercero']}],
          'nota': 'Pide al usuario que elija cuál terminar.',
        },
        opciones: [
          for (final d in lista)
            OpcionElegible(
              titulo: '${d['documento']}',
              detalle: [d['origen'], d['tercero']].whereType<String>().join(' · '),
              mensaje: 'Termina la recepción ${d['documento']}',
            ),
        ],
      );
    }
    final plan = PlanTerminarRecepcion.de(hallados.first);
    if (plan == null) return ResultadoHerramienta(_error('La recepción no trae id. No se terminó nada.'));

    // Responsable: si es otro usuario no se termina; si no hay, se ofrece asignarse.
    final usuarioId = await PrefUtils.getUserId();
    var asignado = false;
    switch (plan.responsableDe(usuarioId)) {
      case EstadoResponsable.otro:
        return ResultadoHerramienta({
          'bloqueado': true,
          'documento': plan.documento,
          'responsable': plan.responsable ?? 'otro usuario',
          'nota': 'La recepción tiene como responsable a ${plan.responsable ?? 'otro usuario'}. '
              'Solo el responsable puede terminarla; no se terminó.',
        });
      case EstadoResponsable.sinAsignar:
        final nombre = await PrefUtils.getUserName();
        final s = SolicitudConfirmacion(
          titulo: 'Asignar responsable',
          subtitulo: plan.documento,
          filas: [FilaConfirmacion('Responsable', nombre.isEmpty ? 'Tú' : nombre, antes: 'Sin asignar')],
          aviso: 'La recepción no tiene responsable. ¿Quieres asignarte como responsable para poder terminarla?',
          opciones: const [OpcionConfirmacion('asignar', 'Confirmar')],
          textoCancelar: 'No',
        );
        if (!await confirmar(s)) {
          return ResultadoHerramienta({
            'cancelado': true,
            'documento': plan.documento,
            'nota': 'El usuario no quiso asignarse como responsable. La recepción necesita un responsable; no se terminó.',
          });
        }
        final error = await _asignarResponsable(plan, usuarioId, nombre);
        if (error != null) return ResultadoHerramienta(_error('$error No se terminó la recepción.'));
        asignado = true;
      case EstadoResponsable.propio:
        break;
    }

    // "Imprimir" abre las impresoras y vuelve a mostrar la tarjeta.
    late final bool backorder;
    var impreso = false;
    while (true) {
      final s = SolicitudConfirmacion(
        titulo: 'Terminar recepción',
        subtitulo: plan.documento,
        filas: plan.filas,
        aviso: plan.aviso,
        opciones: plan.opciones,
      );
      if (!await confirmar(s)) {
        return ResultadoHerramienta({'cancelado': true, 'documento': plan.documento, 'nota': 'El usuario canceló. No se terminó.'});
      }
      final opcion = s.eleccion.opcion ?? 'confirmar';
      if (opcion == 'imprimir') {
        final imprimir = imprimirDocumento;
        if (imprimir != null) {
          await imprimir(plan.id, plan.bodegaId ?? 1);
          impreso = true;
        }
        continue;
      }
      backorder = plan.backorderPara(opcion);
      break;
    }

    var r = await _completarRecepcion(plan.id, backorder);
    if (r['tipo_error'] == 'LOTE_VENCIDO') {
      final detalles = (r['detalles'] as List?)?.whereType<Map>().toList() ?? const [];
      final s = SolicitudConfirmacion(
        titulo: 'Lotes vencidos',
        subtitulo: plan.documento,
        filas: const [],
        aviso: '${r['msg'] ?? 'La recepción tiene lotes vencidos.'} ¿Deseas continuar de todas formas?',
        tituloItems: detalles.isEmpty ? null : 'Lotes (${detalles.length})',
        items: [
          for (final d in detalles)
            ItemDetalle(
              '${d['producto'] ?? ''}',
              ['Lote: ${d['lote'] ?? '-'}', 'Vence: ${d['fecha_vencimiento'] ?? '-'}'],
              cantidad: d['cantidad'] == null ? null : formatCantidad(DocumentosOperacion.numero(d['cantidad']) ?? 0),
            ),
        ],
        opciones: const [OpcionConfirmacion('continuar', 'Continuar')],
      );
      if (!await confirmar(s)) {
        return ResultadoHerramienta({
          'cancelado': true,
          'documento': plan.documento,
          'nota': 'Tiene lotes vencidos y el usuario no quiso continuar. No se terminó.',
        });
      }
      r = await _completarRecepcion(plan.id, backorder, loteVencido: true);
    }
    if (r['error'] != null) return ResultadoHerramienta(_error('${r['error']} No se terminó la recepción.'));
    if (r['code'] != 200) {
      return ResultadoHerramienta(_error('${r['msg'] ?? 'El WMS no terminó la recepción.'} No se terminó.'));
    }

    // Igual que la pantalla: hora de fin y la recepción queda terminada localmente.
    final hora = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
    try {
      final entradas = DataBaseSqlite().entradasRepository;
      await entradas.setFieldTableEntrada(plan.id, 'end_time_reception', hora);
      await entradas.setFieldTableEntrada(plan.id, 'is_finish', 1);
      await RecepcionRepository().sendTime(plan.id, 'end_time_reception', hora, false);
    } catch (e) {
      debugPrint('terminar_recepcion: no se pudo marcar la hora de fin: $e');
    }
    return ResultadoHerramienta({
      'terminada': true,
      'documento': plan.documento,
      if (asignado) 'se_asigno_responsable': true,
      'backorder_creado': backorder && plan.faltante,
      if (impreso) 'se_abrio_impresion': true,
      'mensaje_odoo': r['msg'],
    });
  }

  /// asignar_responsable con el usuario de la sesión. Como la pantalla: guarda
  /// el responsable en la tabla local y, si no había empezado, marca el inicio.
  /// Devuelve el motivo si falla.
  Future<String?> _asignarResponsable(PlanTerminarRecepcion plan, int usuarioId, String nombre) async {
    final resp = await _api.postPacking(
      endpoint: 'asignar_responsable',
      body: {
        'params': {'id_recepcion': plan.id, 'id_responsable': usuarioId},
      },
      isLoadinDialog: false,
    );
    if (ApiRequestService.isClientNetworkError(resp)) return 'Sin conexión con el servidor del WMS.';
    if (resp.statusCode >= 400) return 'El WMS respondió ${resp.statusCode}.';
    final json = jsonDecode(utf8.decode(resp.bodyBytes));
    if (json is Map && json['error'] is Map) {
      return (json['error'] as Map)['code'] == 100
          ? 'La sesión del WMS expiró. El usuario debe volver a iniciar sesión.'
          : '${(json['error'] as Map)['message'] ?? 'Error del WMS'}';
    }
    final res = json is Map ? json['result'] : null;
    if (res is! Map || res['code'] != 200) {
      return '${res is Map ? res['msg'] ?? '' : ''}'.trim().isNotEmpty
          ? '${(res as Map)['msg']}'
          : 'No se pudo asignar: la recepción ya tiene un responsable.';
    }
    try {
      final entradas = DataBaseSqlite().entradasRepository;
      await entradas.setFieldTableEntrada(plan.id, 'responsable_id', usuarioId);
      await entradas.setFieldTableEntrada(plan.id, 'responsable', nombre);
      await entradas.setFieldTableEntrada(plan.id, 'is_selected', 1);
      if (plan.inicio == null) {
        final hora = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
        await entradas.setFieldTableEntrada(plan.id, 'start_time_reception', hora);
        await entradas.setFieldTableEntrada(plan.id, 'is_started', 1);
        await RecepcionRepository().sendTime(plan.id, 'start_time_reception', hora, false);
      }
    } catch (e) {
      debugPrint('terminar_recepcion: responsable asignado, pero falló la base local: $e');
    }
    return null;
  }

  /// complete_recepcion (o su variante de lotes vencidos). Devuelve el
  /// `result` de Odoo, o {'error': motivo}.
  Future<Map<String, dynamic>> _completarRecepcion(int id, bool backorder, {bool loteVencido = false}) async {
    final resp = await _api.postPacking(
      endpoint: loteVencido ? 'complete_recepcion/expire' : 'complete_recepcion',
      body: {
        'params': {
          'id_recepcion': id,
          'crear_backorder': backorder,
          if (loteVencido) 'confirmar_caducados': true,
        },
      },
      isLoadinDialog: false,
    );
    if (ApiRequestService.isClientNetworkError(resp)) return {'error': 'Sin conexión con el servidor del WMS.'};
    if (resp.statusCode > 500) return {'error': 'El WMS respondió ${resp.statusCode}.'};
    final json = jsonDecode(utf8.decode(resp.bodyBytes));
    if (json is Map && json['error'] is Map) {
      final err = json['error'] as Map;
      return {
        'error': err['code'] == 100
            ? 'La sesión del WMS expiró. El usuario debe volver a iniciar sesión.'
            : '${(err['data'] is Map ? (err['data'] as Map)['message'] : null) ?? err['message'] ?? 'Error del WMS'}',
      };
    }
    final res = json is Map ? json['result'] : null;
    return res is Map ? Map<String, dynamic>.from(res) : {'error': 'El WMS no devolvió respuesta.'};
  }

  /// Informe de uno o varios documentos pendientes (con gráficas en el chat).
  Future<ResultadoHerramienta> _informeDocumentos(Map<String, dynamic> a) async {
    final clave = '${a['tipo'] ?? ''}'.trim();
    final busqueda = '${a['busqueda'] ?? ''}'.trim();
    final varios = a['varios'] == true;
    final tipo = DocumentosOperacion.tipos[clave];
    if (tipo == null) {
      return ResultadoHerramienta(_error(
        'Tipo de documento desconocido. Usa uno de: ${DocumentosOperacion.tipos.keys.join(', ')}.',
      ));
    }
    if (!varios && busqueda.isEmpty) {
      return ResultadoHerramienta(_error('Indica el documento (consecutivo WMS, origen o tercero) o pide el informe de varios.'));
    }
    final motivo = DocumentosOperacion.bloqueo(tipo, await PrefUtils.getUserRol());
    if (motivo != null) return ResultadoHerramienta(_error(motivo));
    final (docs, error) = await _listadoDocumentos(tipo);
    if (docs == null) return ResultadoHerramienta(_error(error!));
    return informeDe(clave, docs, busqueda, varios: varios);
  }

  /// Arma la respuesta de `informe_documentos` a partir del listado.
  @visibleForTesting
  static ResultadoHerramienta informeDe(
    String clave,
    List<Map<String, dynamic>> docs,
    String busqueda, {
    required bool varios,
  }) {
    final tipo = DocumentosOperacion.tipos[clave]!;
    final elegidos = busqueda.isEmpty ? docs : DocumentosOperacion.buscar(docs, busqueda);
    if (elegidos.isEmpty) {
      return ResultadoHerramienta({
        'tipo': tipo.nombre,
        'documentos': 0,
        'total_pendientes': docs.length,
        'nota': busqueda.isEmpty
            ? 'No hay documentos pendientes de ${tipo.nombre} asignables a este usuario.'
            : 'Ningún documento pendiente de ${tipo.nombre} coincide con "$busqueda". Los terminados no aparecen.',
      });
    }
    if (!varios && elegidos.length > 1) {
      final lista = elegidos.take(10).map((d) => DocumentosOperacion.resumen(clave, d)).toList();
      return ResultadoHerramienta(
        {
          'tipo': tipo.nombre,
          'encontrados': elegidos.length,
          'documentos': [
            for (final d in lista)
              {
                'documento': d['documento'],
                if (d['origen'] != null) 'origen': d['origen'],
                if (d['tercero'] != null) 'tercero': d['tercero'],
              },
          ],
          'nota': 'Varios coinciden: que elija uno o pida el informe de todos.',
        },
        opciones: [
          for (final d in lista)
            OpcionElegible(
              titulo: '${d['documento']}',
              detalle: [d['origen'], d['tercero']].whereType<String>().join(' · '),
              mensaje: 'Genera el informe del documento ${d['documento']} (${tipo.nombre})',
            ),
        ],
      );
    }
    final r = InformeDocumentos.armar(clave, elegidos, filtro: varios ? busqueda : '');
    return ResultadoHerramienta(r.respuesta, informe: r.informe);
  }

  /// Arma la respuesta de `consultar_documento` a partir del listado.
  @visibleForTesting
  static ResultadoHerramienta documentoEncontrado(
    String clave,
    List<Map<String, dynamic>> docs,
    String busqueda,
  ) {
    final tipo = DocumentosOperacion.tipos[clave]!;
    final hallados = DocumentosOperacion.buscar(docs, busqueda);
    if (hallados.isEmpty) {
      return ResultadoHerramienta({
        'tipo': tipo.nombre,
        'encontrados': 0,
        'total_pendientes': docs.length,
        'nota': 'No está entre los documentos pendientes de ${tipo.nombre} asignables a este usuario. '
            'Los terminados o de otras bodegas no aparecen.',
      });
    }
    if (hallados.length > 1) {
      final lista = hallados.take(10).map((d) => DocumentosOperacion.resumen(clave, d)).toList();
      return ResultadoHerramienta(
        {
          'tipo': tipo.nombre,
          'encontrados': hallados.length,
          'documentos': [
            for (final d in lista)
              {
                'documento': d['documento'],
                if (d['origen'] != null) 'origen': d['origen'],
                if (d['tercero'] != null) 'tercero': d['tercero'],
                if (d['estado'] != null) 'estado': d['estado'],
              },
          ],
        },
        opciones: [
          for (final d in lista)
            OpcionElegible(
              titulo: '${d['documento']}',
              detalle: [d['origen'], d['tercero']].whereType<String>().join(' · '),
              mensaje: 'Consulta el documento ${d['documento']} (${tipo.nombre})',
            ),
        ],
      );
    }
    final d = DocumentosOperacion.resumen(clave, hallados.first);
    final pendientes = (d['pendientes'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    String? avance() {
      if (d['total'] == null && d['avance_porcentaje'] == null) return null;
      final partes = [
        if (d['total'] != null) '${d['procesadas'] ?? 0} de ${d['total']} ${d['unidad']}',
        if (d['avance_porcentaje'] != null) '${formatCantidad(d['avance_porcentaje'] as num)} %',
      ];
      return partes.join(' · ');
    }

    return ResultadoHerramienta(
      {'encontrados': 1, ...d, if (DocumentosAsignados.tipos.contains(clave)) 'se_puede_abrir': true},
      // Botón para ir a la pantalla del módulo con este documento.
      opciones: [
        if (DocumentosAsignados.tipos.contains(clave))
          OpcionElegible(
            titulo: 'Abrir en ${tipo.nombre}',
            detalle: 'Ir a la pantalla con este documento cargado',
            mensaje: 'Abre el documento ${d['documento']} (${tipo.nombre})',
            tipo: TipoOpcion.abrir,
          ),
      ],
      ficha: FichaResumen(
        tipo: TipoFicha.documento,
        titulo: '${d['documento']}',
        etiqueta: avance(),
        lineas: [
          '${d['tipo']}${d['estado'] == null ? '' : ' · ${d['estado']}'}',
          if (d['origen'] != null) 'Origen: ${d['origen']}',
          if (d['tercero'] != null) 'Tercero: ${d['tercero']}',
          if (d['responsable'] != null) 'Responsable: ${d['responsable']}',
          if (d['inicio'] != null) 'Inicio: ${d['inicio']}${d['fin'] == null ? '' : ' · Fin: ${d['fin']}'}',
          if (d['tiempo_en_curso'] != null) 'En curso: ${d['tiempo_en_curso']}',
          if (d['duracion'] != null) 'Duración: ${d['duracion']}',
        ],
        items: [
          for (final l in pendientes)
            ItemDetalle(
              '${l['producto'] ?? 'Línea'}',
              [
                if (l['ubicacion'] != null) '${l['ubicacion']}',
                if (l['lote'] != null) 'Lote ${l['lote']}',
              ],
              cantidad: l['cantidad'] == null
                  ? null
                  : '${formatCantidad(l['cantidad'] as num)}${l['unidad'] == null ? '' : ' ${l['unidad']}'}',
            ),
        ],
      ),
    );
  }

  /// Versión de la app y datos del equipo, todo local (sin Odoo).
  Future<ResultadoHerramienta> _infoDispositivo() async {
    final info = await PackageInfo.fromPlatform();
    return ResultadoHerramienta(infoDispositivoDe(
      version: info.version,
      build: info.buildNumber,
      modelo: await PrefUtils.getModeloPDA(),
      fabricante: await PrefUtils.getFabricantePDA(),
      mac: await PrefUtils.getMacPDA(),
      deviceId: await PrefUtils.getDeviceIdPDA(),
      servidor: await PrefUtils.getEnterprise(),
      usuario: await PrefUtils.getUserName(),
      rol: await PrefUtils.getUserRol(),
    ));
  }

  /// Respuesta de `info_dispositivo`: sin campos vacíos. El device_id es la
  /// MAC salvo que la MAC sea vacía o genérica; entonces es el IMEI.
  @visibleForTesting
  static Map<String, dynamic> infoDispositivoDe({
    required String version,
    required String build,
    required String modelo,
    required String fabricante,
    required String mac,
    required String deviceId,
    required String servidor,
    required String usuario,
    required String rol,
  }) {
    String? v(String s) => s.trim().isEmpty ? null : s.trim();
    return {
      'version_app': version,
      if (v(build) != null) 'build': build,
      if (v(modelo) != null) 'modelo_equipo': modelo,
      if (v(fabricante) != null) 'fabricante': fabricante,
      if (v(deviceId) != null) 'device_id': deviceId,
      if (v(deviceId) != null) 'tipo_device_id': deviceId == mac ? 'MAC' : 'IMEI',
      if (v(servidor) != null) 'servidor': servidor,
      if (v(usuario) != null) 'usuario': usuario,
      if (v(rol) != null) 'rol': rol,
    };
  }

  /// Perfil de `/api/configurations` y cuándo se pidió.
  UserProfile? _perfil;
  DateTime? _perfilHora;
  static const _vigenciaPerfil = Duration(minutes: 10);

  /// Pide el perfil a Odoo. Devuelve el perfil o el motivo del fallo.
  Future<(UserProfile?, String?)> _pedirPerfil() async {
    final r = await _api.get(endpoint: 'configurations', isunecodePath: true, isLoadinDialog: false);
    if (ApiRequestService.isClientNetworkError(r)) return (null, 'Sin conexión con el servidor del WMS.');
    final res = _resultado(r);
    if (res.containsKey('error')) return (null, '${res['error']}');
    final perfil = res['result'];
    if (perfil is! Map) return (null, 'El WMS no devolvió la configuración del usuario.');
    _perfil = UserProfileModel.fromJson(Map<String, dynamic>.from(perfil));
    _perfilHora = DateTime.now();
    return (_perfil, null);
  }

  /// Herramientas que el usuario no puede usar, para no mandárselas a
  /// Claude. Usa el perfil guardado (10 min); si no se puede pedir, no
  /// oculta nada: igual cada acción se revalida antes de ejecutarse.
  Future<List<String>> herramientasOcultas() async {
    try {
      final vigente = _perfilHora != null && DateTime.now().difference(_perfilHora!) < _vigenciaPerfil;
      final perfil = vigente ? _perfil : (await _pedirPerfil()).$1;
      return perfil == null ? const [] : PermisosHerramientas.ocultas(perfil);
    } catch (_) {
      return const [];
    }
  }

  /// Revalida el permiso antes de ejecutar. Las acciones que modifican Odoo
  /// piden el perfil de nuevo y, sin poder verificarlo, no se ejecutan.
  Future<String?> _bloqueo(String herramienta) async {
    final accion = PermisosHerramientas.acciones.contains(herramienta);
    var perfil = accion ? null : _perfil;
    if (perfil == null) {
      final (p, error) = await _pedirPerfil();
      if (p == null) {
        return accion ? 'No se pudo verificar el permiso del usuario ($error). No se cambió nada.' : null;
      }
      perfil = p;
    }
    final motivo = PermisosHerramientas.bloqueo(herramienta, perfil);
    return motivo == null ? null : '$motivo${accion ? ' No se cambió nada.' : ''}';
  }

  /// Módulo de la herramienta → título de la sección en la pantalla de permisos.
  static const seccionDeModulo = {
    'generales': 'Accesos Generales',
    'picking': 'Permisos Picking',
    'packing': 'Permisos Packing',
    'recepcion': 'Permisos Recepcion',
    'transferencia': 'Permisos Transferencia',
    'inventario': 'Permisos Inventario',
    'informacion_rapida': 'Permisos Informacion Rapida',
    'devolucion': 'Permisos Devolucion',
    'expedicion': 'Permisos Expedicion',
  };

  /// Igual que la pantalla de permisos: solo las secciones que ve el rol.
  @visibleForTesting
  static ResultadoHerramienta misPermisosDe(UserProfile perfil, String modulo) {
    final visibles = PermissionSection.fromProfile(perfil).where((s) => s.isVisibleFor(perfil.rol)).toList();
    final titulo = seccionDeModulo[modulo.trim().toLowerCase()];
    final elegidas = titulo == null ? visibles : visibles.where((s) => s.title == titulo).toList();
    String valor(Object v) => v is bool ? (v ? 'sí' : 'no') : '$v';
    final respuesta = <String, dynamic>{
      'usuario': perfil.name ?? '',
      if (perfil.rol != null) 'rol': perfil.rol,
      if (titulo != null && elegidas.isEmpty)
        'nota': 'La sección $titulo no aplica al rol del usuario (no aparece en su pantalla de permisos).',
      'secciones': [
        for (final s in elegidas)
          {
            'titulo': s.title,
            'permisos': [
              for (final i in s.items)
                {
                  'permiso': i.label,
                  'valor': valor(i.value),
                  // La explicación solo al pedir un módulo: así la lista completa sale corta.
                  if (titulo != null) 'que_hace': i.infoBody,
                },
            ],
          },
      ],
    };
    return ResultadoHerramienta(
      respuesta,
      permisos: elegidas.isEmpty
          ? null
          : PermisosUsuario(perfil: perfil, secciones: [for (final s in elegidas) s.title]),
    );
  }

  /// Arma la respuesta de `mis_bodegas` desde el `result` de configuraciones.
  @visibleForTesting
  static Map<String, dynamic> misBodegasDe(Map<String, dynamic> res) {
    if (res.containsKey('error')) return res;
    final perfil = res['result'];
    if (perfil is! Map) return _error('El WMS no devolvió la configuración del usuario.');
    final bodegas = [
      for (final b in (perfil['allowed_warehouses'] as List? ?? const []))
        if (b is Map) {'id': b['id'], 'nombre': '${b['name'] ?? ''}'},
    ];
    return {
      'usuario': '${perfil['name'] ?? ''}',
      if (perfil['rol'] != null) 'rol': '${perfil['rol']}',
      'total_bodegas': bodegas.length,
      'bodegas': bodegas,
      if (bodegas.isEmpty) 'nota': 'El usuario no tiene bodegas asignadas en su configuración.',
    };
  }

  /// Ubicaciones habilitadas para el usuario (`/api/ubicaciones`), o un
  /// mapa con `error`.
  Future<Object> _listaUbicaciones() async {
    final r = await _api.get(
      endpoint: 'ubicaciones',
      isunecodePath: true,
      isLoadinDialog: false,
    );
    final res = _resultado(r);
    if (res.containsKey('error')) return res;
    final datos = res['result'];
    final lista = datos is List
        ? datos
        : (datos is Map && datos['result'] is List ? datos['result'] as List : const []);
    return lista.whereType<Map>().toList();
  }

  /// Último tramo de una ruta de ubicación: "M0/Existencias/R02N04P06" → "r02n04p06".
  static String _ultimoTramo(String s) => s.split('/').last.trim().toLowerCase();

  /// ¿La ubicación [u] corresponde al texto [t]? Por nombre completo, por el
  /// último tramo del nombre o por código de barras.
  static bool _coincideUbicacion(Map u, String t) {
    final nombre = '${u['name'] ?? ''}'.trim().toLowerCase();
    final barcode = '${u['barcode'] ?? ''}'.trim().toLowerCase();
    final txt = t.trim().toLowerCase();
    final tramo = _ultimoTramo(t);
    return nombre == txt ||
        nombre.endsWith('/$txt') ||
        txt.endsWith('/$nombre') ||
        (tramo.isNotEmpty && (_ultimoTramo(nombre) == tramo || barcode == tramo));
  }

  /// Respaldo cuando un "código" no existe: lo busca como nombre de
  /// ubicación. Si hay una sola, devuelve su detalle como quickinfo.
  Future<Map<String, dynamic>?> _ubicacionPorNombre(String texto) async {
    final lista = await _listaUbicaciones();
    if (lista is! List<Map>) return null;
    final hallado = lista.where((u) => _coincideUbicacion(u, texto)).toList();
    if (hallado.length != 1) return null;
    final id = _entero(hallado.first['id']);
    if (id == null) return null;
    final r = await _quickInfo('transferencias/quickinfo/id', {'id_location': '$id'});
    return r.containsKey('error') ? null : r;
  }

  /// Novedades de picking configuradas en Odoo (`/api/picking_novelties`).
  Future<Map<String, dynamic>> _novedades() async {
    final r = await _api.get(
      endpoint: 'picking_novelties',
      isunecodePath: true,
      isLoadinDialog: false,
    );
    final res = _resultado(r);
    if (res.containsKey('error')) return res;
    final lista = (res['result'] is List ? res['result'] as List : const [])
        .whereType<Map>()
        .map((n) => {'id': n['id'], 'nombre': n['name'], 'codigo': n['code']})
        .toList();
    return {'total_novedades': lista.length, 'novedades': lista};
  }

  static const _maxEmpaques = 30;

  /// Tipos de empaque (`/api/get_packaging_types`), filtrados por nombre o
  /// código de barras si se pide. Las medidas en 0 se omiten.
  Future<Map<String, dynamic>> _tiposEmpaque(String filtro) async {
    final r = await _api.get(
      endpoint: 'api/get_packaging_types',
      isunecodePath: false,
      isLoadinDialog: false,
    );
    final res = _resultado(r);
    if (res.containsKey('error')) return res;
    final todos = (res['result'] is List ? res['result'] as List : const []).whereType<Map>().toList();
    final f = filtro.toLowerCase();
    final hallados = f.isEmpty
        ? todos
        : todos
            .where((e) =>
                '${e['name'] ?? ''}'.toLowerCase().contains(f) ||
                '${e['barcode'] ?? ''}'.toLowerCase() == f)
            .toList();
    Map<String, dynamic> resumen(Map e) {
      final m = <String, dynamic>{
        'id': e['id'],
        'nombre': e['name'],
        if (e['barcode'] is String && (e['barcode'] as String).isNotEmpty) 'codigo_barras': e['barcode'],
      };
      for (final (k, v) in [
        ('peso_max', e['max_weight']),
        ('alto', e['height']),
        ('ancho', e['width']),
        ('largo', e['packaging_length']),
      ]) {
        if (v is num && v != 0) m[k] = v;
      }
      if (m.length > 3 && e['tamaño'] != null) m['unidad_medidas'] = e['tamaño'];
      final t = e['transportista'];
      if (t != null && t != false && t != 'none') m['transportista'] = t;
      return m;
    }
    return {
      'total_tipos_empaque': todos.length,
      if (f.isNotEmpty) 'filtro': filtro,
      if (f.isNotEmpty) 'coinciden': hallados.length,
      'tipos_empaque': hallados.take(_maxEmpaques).map(resumen).toList(),
      if (hallados.length > _maxEmpaques) 'nota': 'Solo se muestran los primeros $_maxEmpaques; pide un filtro.',
    };
  }

  Future<Map<String, dynamic>> _ubicaciones(String filtro) async {
    final res = await _listaUbicaciones();
    if (res is Map<String, dynamic>) return res;
    final lista = res as List<Map>;

    final f = filtro.toLowerCase();
    final filtradas = lista.where((u) {
      if (f.isEmpty) return true;
      return '${u['name'] ?? ''} ${u['barcode'] ?? ''}'.toLowerCase().contains(f) ||
          _coincideUbicacion(u, filtro);
    }).toList();

    return {
      'total_ubicaciones': lista.length,
      if (f.isNotEmpty) 'filtro': filtro,
      if (f.isNotEmpty) 'coinciden': filtradas.length,
      'ubicaciones': filtradas
          .take(_maxUbicaciones)
          .map((u) => {
                'id': u['id'],
                'nombre': u['name'],
                'codigo_barras': u['barcode'],
                'almacen': u['warehouse_name'],
              })
          .toList(),
      if (filtradas.length > _maxUbicaciones)
        'nota': 'Se muestran $_maxUbicaciones de ${filtradas.length}. Pide un filtro más preciso.',
    };
  }

  // ─── PuertoTransferencia: lo que el modo transferencia pide a Odoo ───

  @override
  Future<String> duenoTransferencia() async =>
      '${await PrefUtils.getUserId()}@${await PrefUtils.getEnterprise()}';

  @override
  Future<int> operarioTransferencia() => PrefUtils.getUserId();

  @override
  Future<UbicacionBorrador> ubicacionTransferencia(int id) async {
    final m = await _quickInfo('transferencias/quickinfo/id', {'id_location': '$id'});
    if (m.containsKey('error')) throw ErrorTransferencia('${m['error']}');
    final u = InfoRapidaRemoteModel.fromResultMap(m);
    if (u is! UbicacionInfo) throw ErrorTransferencia('No se encontró la ubicación $id.');
    // El almacén (id_almacen de la transferencia) viene en /api/ubicaciones.
    final lista = await _listaUbicaciones();
    final fila = lista is List<Map> ? lista.where((x) => _entero(x['id']) == id).firstOrNull : null;
    return UbicacionBorrador(
      id: id,
      nombre: u.nombreCompleto ?? u.nombre,
      almacenId: _entero(fila?['id_warehouse']) ?? 0,
      almacen: u.nombreAlmacen ?? (fila?['warehouse_name'] as String?),
    );
  }

  @override
  Future<ProductoTransferencia> productoTransferencia(int id) async {
    final p = await _productoBasico(id);
    if (p.containsKey('error')) throw ErrorTransferencia('${p['error']}');
    String? texto(dynamic v) => v is String && v.isNotEmpty ? v : null;
    return ProductoTransferencia(
      nombre: '${p['display_name']}',
      referencia: texto(p['default_code']),
      codigoBarras: texto(p['barcode']),
      unidad: p['uom_id'] is List && (p['uom_id'] as List).length > 1 ? '${p['uom_id'][1]}' : null,
      manejaLote: p['tracking'] == 'lot',
    );
  }

  @override
  Future<LoteTransferencia?> loteTransferencia(int productId, int loteId) async {
    final lotes = await _lotes(productId);
    if (lotes == null) throw const ErrorTransferencia('No se pudieron consultar los lotes.');
    final l = lotes.where((x) => x.id == loteId).firstOrNull;
    if (l == null) return null;
    final v = l.expirationDate;
    return LoteTransferencia(l.name ?? '$loteId', vence: v is String && v.isNotEmpty ? v.split(' ').first : null);
  }

  @override
  Future<StockTransferencia> validarStockTransferencia({
    required int productId,
    required int ubicacionId,
    required int loteId,
    required double cantidad,
  }) async {
    final r = await _api.getInfo(
      endpoint: 'validar_stock',
      body: {
        'params': {
          'id_producto': productId,
          'id_ubicacion': ubicacionId,
          'id_lote': loteId,
          'cantidad_requerida': cantidad,
        },
      },
      isLoadinDialog: false,
    );
    if (ApiRequestService.isClientNetworkError(r)) {
      throw const ErrorTransferencia('Sin conexión con el WMS para validar el stock.');
    }
    final json = jsonDecode(utf8.decode(r.bodyBytes));
    if (json is Map && json['error'] is Map) {
      final err = json['error'] as Map;
      throw ErrorTransferencia(err['code'] == 100
          ? 'La sesión del WMS expiró. El usuario debe volver a iniciar sesión.'
          : '${err['message'] ?? 'Error del WMS al validar el stock'}');
    }
    final res = json is Map && json['result'] is Map ? json['result'] as Map : const {};
    final resumen = res['resumen_stock'] is Map ? res['resumen_stock'] as Map : const {};
    final disp = resumen['stock_disponible_calculado'];
    return StockTransferencia(
      suficiente: res['code'] == 200 && resumen['es_suficiente'] == true,
      disponible: disp is num ? disp.toDouble() : null,
      mensaje: res['msg'] is String ? res['msg'] as String : null,
    );
  }

  @override
  Future<List<ExistenciaUbicacion>> existenciasUbicacion(int id) async {
    final m = await _quickInfo('transferencias/quickinfo/id', {'id_location': '$id'});
    if (m.containsKey('error')) throw ErrorTransferencia('${m['error']}');
    final u = InfoRapidaRemoteModel.fromResultMap(m);
    if (u is! UbicacionInfo) throw ErrorTransferencia('No se encontró la ubicación $id.');
    return [
      for (final p in u.productos)
        if (p.id > 0)
          ExistenciaUbicacion(
            productId: p.id,
            producto: p.producto,
            codigoBarras: p.codigoBarras.isEmpty ? null : p.codigoBarras,
            loteId: p.loteId ?? 0,
            lote: p.lote,
            vence: p.fechaVencimiento?.split(' ').first,
            cantidad: p.cantidad,
            unidad: p.unidadMedida,
            idPropietario: p.idPropietario ?? 0,
          ),
    ];
  }

  @override
  Future<Map<String, dynamic>> crearTransferencia(Map<String, dynamic> params) async {
    final r = await _api.postPacking(
      endpoint: 'transferencias/create_trasferencia',
      body: {'params': params},
      isLoadinDialog: false,
    );
    if (ApiRequestService.isClientNetworkError(r)) {
      // 408 = timeout: la petición pudo llegar a Odoo.
      throw ErrorTransferencia(
        r.statusCode == 408 ? 'El WMS tardó demasiado en responder.' : 'Sin conexión con el WMS.',
        incierto: r.statusCode == 408,
      );
    }
    final res = _resultado(r);
    if (res.containsKey('error')) throw ErrorTransferencia('El WMS no creó la transferencia: ${res['error']}');
    return res;
  }

  /// Desenvuelve la respuesta JSON-RPC de Odoo.
  Map<String, dynamic> _resultado(http.Response r) {
    if (r.statusCode >= 400) {
      return _error('El WMS respondió ${r.statusCode}.');
    }
    final json = jsonDecode(utf8.decode(r.bodyBytes));
    if (json is! Map) return _error('Respuesta inesperada del WMS.');

    final err = json['error'];
    if (err is Map) {
      if (err['code'] == 100) {
        return _error('La sesión del WMS expiró. El usuario debe volver a iniciar sesión.');
      }
      return _error('${err['message'] ?? 'Error del WMS'}');
    }

    final result = json['result'];
    if (result is Map) {
      final code = result['code'];
      if (code != null && code != 200) {
        return _error('${result['msg'] ?? 'Sin resultados'}');
      }
      return Map<String, dynamic>.from(result);
    }
    return {'result': result};
  }

  /// Para el usuario el sistema es "el WMS": también en los errores que
  /// vienen tal cual del servidor ("Odoo Server Error").
  static Map<String, dynamic> _error(String msg) => {'error': sinOdoo(msg)};

  static String sinOdoo(String s) => s.replaceAll(RegExp(r'\bOdoo\b', caseSensitive: false), 'WMS');

  static int? _entero(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toInt();
    return int.tryParse('$v'.split('.').first);
  }
}
