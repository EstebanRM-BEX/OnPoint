import 'package:intl/intl.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/local/transferencia_borrador_db.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/ficha_resumen.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/info_rapida/presentation/utils/info_rapida_format.dart';

/// Error de una consulta a Odoo durante la transferencia. [incierto]: la
/// petición pudo llegar a Odoo (timeout): no se sabe si se aplicó.
class ErrorTransferencia implements Exception {
  final String mensaje;
  final bool incierto;
  const ErrorTransferencia(this.mensaje, {this.incierto = false});
  @override
  String toString() => mensaje;
}

class ProductoTransferencia {
  final String nombre;
  final String? referencia;
  final String? codigoBarras;
  final String? unidad;
  final bool manejaLote;
  const ProductoTransferencia({
    required this.nombre,
    this.referencia,
    this.codigoBarras,
    this.unidad,
    required this.manejaLote,
  });
}

class LoteTransferencia {
  final String nombre;
  final String? vence;
  const LoteTransferencia(this.nombre, {this.vence});
}

class StockTransferencia {
  final bool suficiente;
  final double? disponible;
  final String? mensaje;
  const StockTransferencia({required this.suficiente, this.disponible, this.mensaje});
}

/// Un registro de stock de una ubicación (puede haber varios por producto y
/// lote: uno por caja o paquete).
class ExistenciaUbicacion {
  final int productId;
  final String producto;
  final String? codigoBarras;
  final int loteId;
  final String? lote;
  final String? vence;
  final double cantidad;
  final String? unidad;
  final int idPropietario;
  const ExistenciaUbicacion({
    required this.productId,
    required this.producto,
    this.codigoBarras,
    this.loteId = 0,
    this.lote,
    this.vence,
    required this.cantidad,
    this.unidad,
    this.idPropietario = 0,
  });
}

/// Lo que la transferencia necesita de Odoo y de la sesión. Lo implementa
/// `AgenteToolsExecutor` con los mismos endpoints de la app.
abstract class PuertoTransferencia {
  /// usuario@empresa: el borrador es de quien lo armó.
  Future<String> duenoTransferencia();
  Future<UbicacionBorrador> ubicacionTransferencia(int id);
  Future<ProductoTransferencia> productoTransferencia(int id);

  /// null si el lote no es de ese producto.
  Future<LoteTransferencia?> loteTransferencia(int productId, int loteId);

  /// `validar_stock`: ¿hay [cantidad] del producto/lote en la ubicación?
  Future<StockTransferencia> validarStockTransferencia({
    required int productId,
    required int ubicacionId,
    required int loteId,
    required double cantidad,
  });

  /// Productos con stock en la ubicación (quickinfo de la ubicación).
  Future<List<ExistenciaUbicacion>> existenciasUbicacion(int id);

  /// `transferencias/create_trasferencia`: devuelve el `result` de Odoo.
  Future<Map<String, dynamic>> crearTransferencia(Map<String, dynamic> params);
  Future<int> operarioTransferencia();
}

/// Resultado de una herramienta de transferencia: respuesta para el agente
/// y, si aplica, ficha para el chat.
class SalidaTransferencia {
  final Map<String, dynamic> respuesta;
  final FichaResumen? ficha;
  const SalidaTransferencia(this.respuesta, {this.ficha});
}

/// Modo transferencia del asistente: el usuario fija origen y destino, va
/// agregando productos (validados contra el stock del origen) a un borrador
/// en SQLite y al final crea la transferencia tras confirmarla en la app.
class AgenteTransferencia {
  final PuertoTransferencia _odoo;
  final TransferenciaBorradorDb _db;
  final DateTime Function() _ahora;

  AgenteTransferencia(this._odoo, {TransferenciaBorradorDb? db, DateTime Function()? ahora})
      : _db = db ?? TransferenciaBorradorDb(),
        _ahora = ahora ?? DateTime.now;

  static const nombres = {
    'transferencia_estado',
    'transferencia_ubicacion',
    'transferencia_agregar',
    'transferencia_quitar',
    'transferencia_cargar_origen',
    'transferencia_crear',
    'transferencia_descartar',
  };

  static final _fecha = DateFormat('yyyy-MM-dd HH:mm:ss');


  Future<SalidaTransferencia> ejecutar(String nombre, Map<String, dynamic> a, ConfirmarAccion? confirmar) async {
    try {
      final dueno = await _odoo.duenoTransferencia();
      return switch (nombre) {
        'transferencia_estado' => _estado(dueno),
        'transferencia_ubicacion' => _ubicacion(dueno, a),
        'transferencia_agregar' => _agregar(dueno, a),
        'transferencia_quitar' => _quitar(dueno, a),
        'transferencia_cargar_origen' => _cargarOrigen(dueno, a),
        'transferencia_crear' => _crear(dueno, confirmar),
        'transferencia_descartar' => _descartar(dueno, confirmar),
        _ => Future.value(_error('Herramienta desconocida: $nombre')),
      };
    } on ErrorTransferencia catch (e) {
      return _error(e.mensaje);
    }
  }

  static SalidaTransferencia _error(String msg) => SalidaTransferencia({'error': AgenteToolsExecutor.sinOdoo(msg)});

  static int? _entero(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}'.split('.').first);

  static double? _numero(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('${v ?? ''}'.replaceAll(',', '.'));

  static String _cant(ItemBorrador i) => '${formatCantidad(i.cantidad)}${i.unidad == null ? '' : ' ${i.unidad}'}';

  Map<String, dynamic> _datos(Borrador b) => {
        'origen': b.origen?.aMapa(),
        'destino': b.destino?.aMapa(),
        'total_productos': b.items.length,
        'productos': [
          for (final i in b.items)
            {
              'item_id': i.id,
              'producto': i.producto,
              if (i.referencia != null) 'referencia': i.referencia,
              if (i.lote != null) 'lote': i.lote,
              'cantidad': i.cantidad,
              if (i.unidad != null) 'unidad': i.unidad,
            },
        ],
        'falta': [
          if (b.origen == null) 'origen',
          if (b.destino == null) 'destino',
          if (b.items.isEmpty) 'productos',
        ],
      };

  /// Un producto de la lista tal como se muestra en el chat.
  static ItemDetalle _detalle(ItemBorrador i) => ItemDetalle(
        i.producto,
        [
          if (i.lote != null) 'Lote: ${i.lote}${i.vence == null ? '' : ' · Vence ${i.vence}'}',
          [if (i.codigoBarras != null) 'Barcode: ${i.codigoBarras}', if (i.referencia != null) 'Código: ${i.referencia}']
              .join(' · '),
        ].where((l) => l.isNotEmpty).toList(),
        cantidad: _cant(i),
      );

  FichaResumen _ficha(Borrador b, {String? etiqueta}) => FichaResumen(
        tipo: TipoFicha.transferencia,
        titulo: 'Transferencia en armado',
        lineas: [
          'Origen: ${b.origen?.nombre ?? '(sin definir)'}',
          'Destino: ${b.destino?.nombre ?? '(sin definir)'}',
        ],
        etiqueta: etiqueta ?? '${b.items.length} ${b.items.length == 1 ? 'producto' : 'productos'}',
        items: b.items.map(_detalle).toList(),
      );

  Future<SalidaTransferencia> _estado(String dueno) async {
    final b = await _db.leer(dueno);
    return SalidaTransferencia(
      {'hay_borrador': !b.vacio, ..._datos(b)},
      ficha: b.vacio ? null : _ficha(b),
    );
  }

  Future<SalidaTransferencia> _ubicacion(String dueno, Map<String, dynamic> a) async {
    final tipo = '${a['tipo'] ?? ''}';
    final id = _entero(a['location_id']);
    if (tipo != 'origen' && tipo != 'destino') return _error('tipo debe ser "origen" o "destino".');
    if (id == null) return _error('Falta location_id.');

    final b = await _db.leer(dueno);
    final otra = tipo == 'origen' ? b.destino : b.origen;
    if (otra?.id == id) return _error('El origen y el destino no pueden ser la misma ubicación.');
    if (tipo == 'origen' && b.origen != null && b.origen!.id != id && b.items.isNotEmpty) {
      return _error(
        'Ya hay ${b.items.length} productos agregados desde ${b.origen!.nombre}. Para cambiar el origen '
        'hay que quitarlos o descartar la transferencia. No se cambió nada.',
      );
    }

    final u = await _odoo.ubicacionTransferencia(id);
    await _db.fijarUbicacion(dueno, tipo, u);
    final nuevo = await _db.leer(dueno);
    return SalidaTransferencia({'guardado': true, 'tipo': tipo, ..._datos(nuevo)}, ficha: _ficha(nuevo));
  }

  Future<SalidaTransferencia> _agregar(String dueno, Map<String, dynamic> a) async {
    final productId = _entero(a['product_id']);
    final loteArg = _entero(a['lot_id']) ?? 0;
    final cantidad = _numero(a['cantidad']);
    if (productId == null) return _error('Falta product_id.');
    if (cantidad == null || cantidad <= 0) return _error('La cantidad debe ser mayor que 0.');

    final b = await _db.leer(dueno);
    final origen = b.origen;
    if (origen == null) return _error('Primero hay que definir la ubicación de origen.');

    final p = await _odoo.productoTransferencia(productId);
    var loteId = 0;
    LoteTransferencia? lote;
    if (p.manejaLote) {
      if (loteArg == 0) return _error('El producto maneja lote: falta elegir el lote.');
      lote = await _odoo.loteTransferencia(productId, loteArg);
      if (lote == null) return _error('El lote $loteArg no es de este producto.');
      loteId = loteArg;
    }

    final existente = b.items.where((i) => i.productId == productId && i.loteId == loteId).firstOrNull;
    final total = cantidad + (existente?.cantidad ?? 0);
    final stock = await _odoo.validarStockTransferencia(
      productId: productId,
      ubicacionId: origen.id,
      loteId: loteId,
      cantidad: total,
    );
    if (!stock.suficiente) {
      final disp = stock.disponible == null ? '' : ' Disponible: ${formatCantidad(stock.disponible!)}${p.unidad == null ? '' : ' ${p.unidad}'}.';
      final ya = existente == null ? '' : ' (ya hay ${_cant(existente)} en la lista)';
      return _error(
        'No hay stock suficiente en ${origen.nombre} para ${formatCantidad(total)}$ya.$disp'
        '${stock.mensaje == null || stock.mensaje!.isEmpty ? '' : ' ${stock.mensaje}'} No se agregó.',
      );
    }

    if (existente != null) {
      await _db.sumar(existente.id, cantidad);
    } else {
      await _db.agregar(
        dueno,
        ItemBorrador(
          productId: productId,
          producto: p.nombre,
          referencia: p.referencia,
          codigoBarras: p.codigoBarras,
          loteId: loteId,
          lote: lote?.nombre,
          vence: lote?.vence,
          cantidad: cantidad,
          unidad: p.unidad,
          segundos: _ahora().difference(b.inicio).inSeconds.clamp(0, 1 << 31),
        ),
      );
    }
    final nuevo = await _db.leer(dueno);
    return SalidaTransferencia(
      {
        'agregado': true,
        'producto': p.nombre,
        if (lote != null) 'lote': lote.nombre,
        'cantidad_agregada': cantidad,
        if (existente != null) 'cantidad_total_en_lista': total,
        ..._datos(nuevo),
      },
      ficha: _ficha(nuevo),
    );
  }

  Future<SalidaTransferencia> _quitar(String dueno, Map<String, dynamic> a) async {
    final id = _entero(a['item_id']);
    if (id == null) return _error('Falta item_id.');
    final b = await _db.leer(dueno);
    final item = b.items.where((i) => i.id == id).firstOrNull;
    if (item == null || !await _db.quitar(id)) return _error('Ese producto no está en la lista.');
    final nuevo = await _db.leer(dueno);
    return SalidaTransferencia({'quitado': true, 'producto': item.producto, ..._datos(nuevo)}, ficha: _ficha(nuevo));
  }

  /// Tope de productos (producto + lote) para reubicar en una sola transferencia.
  static const maxCargar = 60;

  /// Reubicar: carga a la lista todo lo disponible en el origen. Agrupa por
  /// producto, lote y propietario, y valida cada grupo con `validar_stock`
  /// para mover solo lo disponible (lo reservado se queda).
  Future<SalidaTransferencia> _cargarOrigen(String dueno, Map<String, dynamic> a) async {
    final reemplazar = a['reemplazar'] == true || '${a['reemplazar']}' == 'true';
    final b = await _db.leer(dueno);
    final origen = b.origen;
    if (origen == null) return _error('Primero hay que definir la ubicación de origen.');
    if (b.items.isNotEmpty && !reemplazar) {
      return _error(
        'La lista ya tiene ${b.items.length} productos. Pregunta al usuario si quiere reemplazarlos por todo '
        'lo de ${origen.nombre} (reemplazar: true). No se cambió nada.',
      );
    }

    final grupos = <String, ExistenciaUbicacion>{};
    for (final e in await _odoo.existenciasUbicacion(origen.id)) {
      if (e.cantidad <= 0) continue;
      final k = '${e.productId}|${e.loteId}|${e.idPropietario}';
      final g = grupos[k];
      grupos[k] = g == null
          ? e
          : ExistenciaUbicacion(
              productId: g.productId,
              producto: g.producto,
              codigoBarras: g.codigoBarras,
              loteId: g.loteId,
              lote: g.lote,
              vence: g.vence,
              cantidad: g.cantidad + e.cantidad,
              unidad: g.unidad,
              idPropietario: g.idPropietario,
            );
    }
    if (grupos.isEmpty) return _error('La ubicación ${origen.nombre} no tiene productos con stock.');
    if (grupos.length > maxCargar) {
      return _error(
        '${origen.nombre} tiene ${grupos.length} productos y lotes distintos; el asistente reubica hasta '
        '$maxCargar. Usa la pantalla de transferencias para esta ubicación.',
      );
    }

    // Validación en tandas de 5 para no saturar Odoo ni tardar de más.
    final lista = grupos.values.toList();
    final stock = <StockTransferencia>[];
    for (var i = 0; i < lista.length; i += 5) {
      stock.addAll(await Future.wait([
        for (final e in lista.skip(i).take(5))
          _odoo.validarStockTransferencia(
            productId: e.productId,
            ubicacionId: origen.id,
            loteId: e.loteId,
            cantidad: e.cantidad,
          ),
      ]));
    }

    final segundos = _ahora().difference(b.inicio).inSeconds.clamp(0, 1 << 31);
    final items = <ItemBorrador>[];
    final omitidos = <Map<String, dynamic>>[];
    for (var i = 0; i < lista.length; i++) {
      final e = lista[i];
      final s = stock[i];
      final mover = s.suficiente ? e.cantidad : (s.disponible ?? 0).clamp(0, e.cantidad).toDouble();
      if (mover <= 0) {
        omitidos.add({'producto': e.producto, if (e.lote != null) 'lote': e.lote, 'motivo': 'sin disponible (reservado)'});
        continue;
      }
      if (mover < e.cantidad) {
        omitidos.add({
          'producto': e.producto,
          if (e.lote != null) 'lote': e.lote,
          'motivo': 'se mueve ${formatCantidad(mover)} de ${formatCantidad(e.cantidad)}; el resto está reservado',
        });
      }
      items.add(ItemBorrador(
        productId: e.productId,
        producto: e.producto,
        codigoBarras: e.codigoBarras,
        loteId: e.loteId,
        lote: e.lote,
        vence: e.vence,
        cantidad: mover,
        unidad: e.unidad,
        idPropietario: e.idPropietario,
        segundos: segundos,
      ));
    }
    if (items.isEmpty) {
      return SalidaTransferencia({
        'error': 'Todo lo que hay en ${origen.nombre} está reservado. No se cargó nada.',
        'omitidos': omitidos,
      });
    }

    await _db.agregarVarios(dueno, items, reemplazar: true);
    final nuevo = await _db.leer(dueno);
    return SalidaTransferencia(
      {
        'cargados': items.length,
        if (omitidos.isNotEmpty) 'omitidos_o_parciales': omitidos,
        ..._datos(nuevo),
      },
      ficha: _ficha(nuevo, etiqueta: 'Reubicar · ${items.length} ${items.length == 1 ? 'producto' : 'productos'}'),
    );
  }

  Future<SalidaTransferencia> _descartar(String dueno, ConfirmarAccion? confirmar) async {
    final b = await _db.leer(dueno);
    if (b.vacio) return const SalidaTransferencia({'descartado': true, 'mensaje': 'No había transferencia en armado.'});
    if (b.items.isNotEmpty) {
      if (confirmar == null) return _error('Esta pantalla no puede pedir confirmación.');
      final ok = await confirmar(SolicitudConfirmacion(
        titulo: 'Descartar transferencia',
        subtitulo: 'Se borrará la lista sin crear nada en el WMS.',
        filas: [FilaConfirmacion('Productos en la lista', '${b.items.length}')],
      ));
      if (!ok) return const SalidaTransferencia({'cancelado': true, 'mensaje': 'No se descartó nada.'});
    }
    await _db.descartar();
    return const SalidaTransferencia({'descartado': true});
  }

  Future<SalidaTransferencia> _crear(String dueno, ConfirmarAccion? confirmar) async {
    final b = await _db.leer(dueno);
    final origen = b.origen;
    final destino = b.destino;
    if (origen == null || destino == null || b.items.isEmpty) {
      return SalidaTransferencia({
        'error': 'La transferencia está incompleta.',
        ..._datos(b),
      });
    }
    if (confirmar == null) return _error('Esta pantalla no puede pedir confirmación.');

    final ok = await confirmar(SolicitudConfirmacion(
      titulo: 'Confirmar transferencia',
      filas: [
        FilaConfirmacion('Ubicación de origen', origen.nombre),
        FilaConfirmacion('Ubicación de destino', destino.nombre),
        FilaConfirmacion('Total de productos', '${b.items.length}'),
      ],
      tituloItems: 'Productos agregados',
      items: [
        for (final i in b.items) _detalle(i),
      ],
    ));
    if (!ok) {
      return const SalidaTransferencia({
        'cancelado': true,
        'mensaje': 'El usuario no confirmó. La lista sigue guardada y no se creó nada.',
      });
    }

    final ahora = _fecha.format(_ahora());
    final Map<String, dynamic> r;
    try {
      r = await _odoo.crearTransferencia({
        'date_start': _fecha.format(b.inicio),
        'date_end': ahora,
        'id_almacen': origen.almacenId,
        'id_ubicacion_origen': origen.id,
        'id_ubicacion_destino': destino.id,
        'id_operario': await _odoo.operarioTransferencia(),
        'fecha_transaccion': ahora,
        'list_items': [
          for (final i in b.items)
            {
              'id_producto': i.productId,
              'cantidad_enviada': i.cantidad,
              'id_lote': i.loteId,
              'time_line': i.segundos,
              'id_propietario': i.idPropietario,
              'quantity_segunda_unidad': 0.0,
            },
        ],
      });
    } on ErrorTransferencia catch (e) {
      return _error(e.incierto
          ? '${e.mensaje} No se sabe si el WMS creó la transferencia: revisa en el WMS antes de volver a '
              'intentarlo. La lista sigue guardada.'
          : '${e.mensaje} No se creó la transferencia; la lista sigue guardada.');
    }

    await _db.descartar();
    final nombre = '${r['nombre_transferencia'] ?? ''}';
    final procesados = r['items_procesados'] is List ? (r['items_procesados'] as List).whereType<Map>().toList() : const <Map>[];
    return SalidaTransferencia(
      {
        'creada': true,
        if (nombre.isNotEmpty) 'nombre': nombre,
        'transferencia_id': r['transferencia_id'],
        if (r['msg'] != null) 'mensaje': r['msg'],
        'total_items': r['total_items'] ?? b.items.length,
        'origen': origen.nombre,
        'destino': destino.nombre,
        if (procesados.isNotEmpty)
          'items_procesados': [
            for (final i in procesados)
              {'producto': i['producto_nombre'], 'cantidad': i['cantidad'], if (i['observacion'] != null) 'observacion': i['observacion']},
          ],
        if (r['total_correcciones'] != null && r['total_correcciones'] != 0) 'total_correcciones': r['total_correcciones'],
      },
      ficha: FichaResumen(
        tipo: TipoFicha.transferencia,
        titulo: nombre.isEmpty ? 'Transferencia creada' : nombre,
        lineas: [
          'Origen: ${origen.nombre}',
          'Destino: ${destino.nombre}',
        ],
        items: b.items.map(_detalle).toList(),
        etiqueta: 'Creada · ${r['total_items'] ?? b.items.length} productos',
      ),
    );
  }
}
