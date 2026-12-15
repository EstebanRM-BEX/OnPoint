/// Consulta de documentos de operación (picking, packing, recepción,
/// transferencia, devolución, conteo y expedición) para el asistente.
///
/// Usa los mismos listados que las pantallas de la app (mapa de endpoints
/// WMS): solo traen los documentos PENDIENTES asignables al usuario. Todo lo
/// que no es red está en funciones estáticas para poder probarlo.
library;

import 'package:flutter/foundation.dart';

/// Cómo se pide el listado de cada tipo.
enum LlamadaListado { getValidation, getApi, postParams, postJsonRpc }

/// Un tipo de documento: con qué endpoint se lista y qué rol lo abre.
class TipoDocumento {
  final String clave;
  final String nombre;
  final String endpoint;
  final LlamadaListado llamada;

  /// Rol del home que abre el módulo; null = cualquiera (expedición).
  final String? rol;

  const TipoDocumento(this.clave, this.nombre, this.endpoint, this.llamada, this.rol);
}

class DocumentosOperacion {
  const DocumentosOperacion._();

  static const tipos = <String, TipoDocumento>{
    'picking_pedido': TipoDocumento('picking_pedido', 'Picking por pedido', 'transferencias/pick', LlamadaListado.getValidation, 'picking'),
    'picking_batch': TipoDocumento('picking_batch', 'Picking por batch', 'batchs', LlamadaListado.getValidation, 'picking'),
    'picking_componentes_batch': TipoDocumento('picking_componentes_batch', 'Picking de componentes por batch', 'batchs/componentes', LlamadaListado.getValidation, 'picking'),
    'picking_componentes_pick': TipoDocumento('picking_componentes_pick', 'Picking de componentes por pick', 'picking/componentes', LlamadaListado.getValidation, 'picking'),
    'picking_cluster': TipoDocumento('picking_cluster', 'Picking cluster', 'api/cluster/picking_batchs', LlamadaListado.getApi, 'picking'),
    'packing_batch': TipoDocumento('packing_batch', 'Packing por batch', 'batch_packing', LlamadaListado.getValidation, 'packing'),
    'packing_pedido': TipoDocumento('packing_pedido', 'Packing por pedido', 'transferencias/pack', LlamadaListado.getValidation, 'packing'),
    'packing_consolidado': TipoDocumento('packing_consolidado', 'Packing consolidado', 'batch_packing_unificado', LlamadaListado.getValidation, 'packing'),
    'transferencia_interna': TipoDocumento('transferencia_interna', 'Transferencia interna', 'transferencias', LlamadaListado.getValidation, 'transfer'),
    'transferencia_multiusuario': TipoDocumento('transferencia_multiusuario', 'Transferencia multiusuario', 'transfer/sessions', LlamadaListado.postJsonRpc, 'transfer'),
    'devolucion_batch': TipoDocumento('devolucion_batch', 'Devolución por batch', 'recepciones/batchs', LlamadaListado.getValidation, 'reception'),
    'devolucion_individual': TipoDocumento('devolucion_individual', 'Devolución individual', 'recepciones/devs', LlamadaListado.getValidation, 'reception'),
    'recepcion_individual': TipoDocumento('recepcion_individual', 'Recepción individual', 'recepciones', LlamadaListado.getValidation, 'reception'),
    'recepcion_multiusuario': TipoDocumento('recepcion_multiusuario', 'Recepción multiusuario', 'receipt/sessions', LlamadaListado.postParams, 'reception'),
    'conteo_fisico': TipoDocumento('conteo_fisico', 'Conteo físico', 'inventory/all_orders', LlamadaListado.getValidation, 'inventory'),
    'expedicion': TipoDocumento('expedicion', 'Expedición', 'transferencias/out', LlamadaListado.getValidation, null),
  };

  /// null si el rol puede consultar ese tipo; si no, el motivo.
  static String? bloqueo(TipoDocumento t, String? rol) {
    if (t.rol == null || rol == t.rol || rol == 'admin') return null;
    const nombres = {
      'picking': 'picking',
      'packing': 'packing',
      'transfer': 'transferencias',
      'reception': 'recepción y devoluciones',
      'inventory': 'inventario',
    };
    return 'El usuario no tiene acceso al módulo de ${nombres[t.rol]} (su rol es ${rol == null || rol.isEmpty ? 'sin rol' : rol}). Se habilita en el WMS.';
  }

  /// Documentos de la respuesta JSON del listado (`result.result`,
  /// `result.data` o la lista directa).
  static List<Map<String, dynamic>> documentosDe(dynamic json) {
    dynamic lista = json;
    if (lista is Map) lista = lista['result'] ?? lista['data'];
    for (var i = 0; i < 3 && lista is Map; i++) {
      lista = lista['result'] ?? lista['data'];
    }
    if (lista is! List) return const [];
    return [for (final d in lista) if (d is Map) Map<String, dynamic>.from(d)];
  }

  /// Campos donde se busca el texto: consecutivo WMS, origen y tercero.
  static const _camposBusqueda = [
    'name', 'nombre', 'picking_name', 'numero_transferencia', 'numero_entrada', 'consecutivo', 'referencia',
    'origin', 'origins', 'documento_origen', 'origin_picking_name', 'purchase_order_name',
    'proveedor', 'cliente', 'contacto', 'contacto_name', 'propietario',
  ];

  /// Listas internas de un batch donde también se busca (origen y tercero
  /// de cada pedido del batch).
  static const _listasInternas = ['list_items', 'lista_pedidos', 'pedidos'];

  static String texto(dynamic v) => _texto(v);

  static String _texto(dynamic v) {
    if (v == null || v == false) return '';
    if (v is List) return v.map(_texto).where((s) => s.isNotEmpty).join(' ');
    return '$v'.trim();
  }

  static String _normalizar(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  static bool _contiene(Map d, String buscado) {
    for (final c in _camposBusqueda) {
      if (_normalizar(_texto(d[c])).contains(buscado)) return true;
    }
    return false;
  }

  /// Documentos que coinciden con [busqueda] (sin importar mayúsculas). Si
  /// alguno coincide exacto por nombre u origen, solo esos.
  static List<Map<String, dynamic>> buscar(List<Map<String, dynamic>> docs, String busqueda) {
    final b = _normalizar(busqueda);
    if (b.isEmpty) return const [];
    final hallados = docs.where((d) {
      if (_contiene(d, b)) return true;
      for (final l in _listasInternas) {
        final items = d[l];
        if (items is List && items.whereType<Map>().any((i) => _contiene(i, b))) return true;
      }
      return false;
    }).toList();
    final exactos = hallados.where((d) {
      for (final c in ['name', 'nombre', 'picking_name', 'origin', 'documento_origen']) {
        if (_normalizar(_texto(d[c])) == b) return true;
      }
      return false;
    }).toList();
    return exactos.isNotEmpty ? exactos : hallados;
  }

  static String? _primero(Map d, List<String> campos) {
    for (final c in campos) {
      final t = _texto(d[c]);
      if (t.isNotEmpty) return t;
    }
    return null;
  }

  static num? numero(dynamic v) => _numero(v);

  static num? _numero(dynamic v) {
    if (v is num) return v;
    if (v is String) return num.tryParse(v);
    return null;
  }

  static List<Map> _lista(Map d, String campo) =>
      d[campo] is List ? (d[campo] as List).whereType<Map>().toList() : const [];

  /// Total, hechas, pendientes (para listar) y unidad del avance.
  static ({int? total, int? hechas, List<Map> pendientes, String unidad, num? porcentaje}) _avance(
    String tipo,
    Map d,
  ) {
    ({int? total, int? hechas, List<Map> pendientes, String unidad, num? porcentaje}) listas(
      String pend,
      String hechas, {
      String unidad = 'líneas',
    }) {
      final p = _lista(d, pend);
      final h = _lista(d, hechas);
      final total = p.isEmpty && h.isEmpty ? _numero(d['numero_lineas'])?.toInt() : p.length + h.length;
      return (total: total, hechas: h.length, pendientes: p, unidad: unidad, porcentaje: null);
    }

    switch (tipo) {
      case 'picking_pedido':
      case 'picking_componentes_pick':
      case 'transferencia_interna':
        return listas('lineas_transferencia', 'lineas_transferencia_enviadas');
      case 'recepcion_individual':
      case 'devolucion_individual':
      case 'devolucion_batch':
        return listas('lineas_recepcion', 'lineas_recepcion_enviadas');
      case 'packing_pedido':
        return listas('lista_productos', 'lista_productos_in_packing', unidad: 'productos');
      case 'expedicion':
        final r = listas('items_pendientes', 'items_validados', unidad: 'ítems');
        final pp = _lista(d, 'items_pack_pendientes');
        final pv = _lista(d, 'items_pack_validados');
        if (pp.isEmpty && pv.isEmpty) return r;
        return (
          total: (r.total ?? 0) + pp.length + pv.length,
          hechas: (r.hechas ?? 0) + pv.length,
          pendientes: [...pp, ...r.pendientes],
          unidad: 'paquetes e ítems',
          porcentaje: null,
        );
      case 'picking_batch':
      case 'picking_componentes_batch':
      case 'picking_cluster':
        final items = _lista(d, 'list_items');
        final pendientes = items.where((i) {
          final pedida = _numero(i['quantity']) ?? _numero(i['cantidad']) ?? 0;
          final hecha = _numero(i['quantity_separate']) ?? 0;
          return i['is_separate'] != 1 && i['is_separate'] != true && hecha < pedida;
        }).toList();
        final total = _numero(d['count_items'])?.toInt() ?? (items.isEmpty ? null : items.length);
        final hechas = _numero(d['completed_items'])?.toInt() ??
            _numero(d['product_separate_qty'])?.toInt() ??
            (items.isEmpty ? null : items.length - pendientes.length);
        return (
          total: total,
          hechas: hechas,
          pendientes: pendientes,
          unidad: 'líneas',
          porcentaje: _numero(d['progress_percentage']),
        );
      case 'packing_batch':
      case 'packing_consolidado':
        final pedidos = _lista(d, 'lista_pedidos');
        final pendientes = pedidos.where((p) => p['is_terminate'] != true && p['is_terminate'] != 1).toList();
        return (
          total: _numero(d['cantidad_pedidos'])?.toInt() ?? (pedidos.isEmpty ? null : pedidos.length),
          hechas: _numero(d['pedido_separate_qty'])?.toInt() ?? (pedidos.isEmpty ? null : pedidos.length - pendientes.length),
          pendientes: pendientes,
          unidad: 'pedidos',
          porcentaje: null,
        );
      case 'conteo_fisico':
        final total = _numero(d['numero_lineas'])?.toInt();
        final hechas = _numero(d['numero_items_contados'])?.toInt();
        return (total: total, hechas: hechas, pendientes: const [], unidad: 'líneas', porcentaje: null);
      case 'recepcion_multiusuario':
      case 'transferencia_multiusuario':
        final total = _numero(d['numero_lineas'])?.toInt() ?? _numero(d['task_count'])?.toInt();
        final pend = _numero(d['pending_tasks'])?.toInt();
        return (
          total: total,
          hechas: total != null && pend != null ? total - pend : null,
          pendientes: const [],
          unidad: 'tareas',
          porcentaje: _numero(d['progress_percent']),
        );
      default:
        return (total: null, hechas: null, pendientes: const [], unidad: 'líneas', porcentaje: null);
    }
  }

  /// Todas las líneas (pendientes y hechas) de un documento, para el
  /// informe. Conteo y multiusuario no traen líneas en el listado.
  static List<Map> lineasDe(String tipo, Map d) {
    List<Map> de(List<String> campos) => [for (final c in campos) ..._lista(d, c)];
    switch (tipo) {
      case 'picking_pedido':
      case 'picking_componentes_pick':
      case 'transferencia_interna':
        return de(['lineas_transferencia', 'lineas_transferencia_enviadas']);
      case 'recepcion_individual':
      case 'devolucion_individual':
      case 'devolucion_batch':
        return de(['lineas_recepcion', 'lineas_recepcion_enviadas']);
      case 'packing_pedido':
        return de(['lista_productos', 'lista_productos_in_packing']);
      case 'expedicion':
        return de(['items_pendientes', 'items_validados']);
      case 'picking_batch':
      case 'picking_componentes_batch':
      case 'picking_cluster':
        return de(['list_items']);
      case 'packing_batch':
      case 'packing_consolidado':
        return [
          for (final p in _lista(d, 'lista_pedidos')) ...[..._lista(p, 'lista_productos'), ..._lista(p, 'lista_productos_in_packing')],
        ];
      default:
        return const [];
    }
  }

  static const maxPendientes = 5;

  /// Una línea pendiente: producto (o pedido), cantidad y ubicación.
  static Map<String, dynamic> lineaDe(Map l) {
    final nombre = _primero(l, ['product_name', 'producto', 'nombre', 'name', 'package_name', 'product']);
    final cantidad = _numero(l['quantity_ordered']) ??
        _numero(l['quantity_to_receive']) ??
        _numero(l['quantity_to_transfer']) ??
        _numero(l['quantity']) ??
        _numero(l['cantidad']) ??
        _numero(l['cantidad_productos']);
    return {
      if (nombre != null) 'producto': nombre,
      if (_primero(l, ['product_code']) case final c?) 'referencia': c,
      if (cantidad != null) 'cantidad': cantidad,
      if (_primero(l, ['uom', 'unidad_medida']) case final u?) 'unidad': u,
      if (_primero(l, ['location_name']) case final u?) 'ubicacion': u,
      if (_primero(l, ['lot_name', 'lote']) case final lote?) 'lote': lote,
    };
  }

  /// Resumen normalizado de un documento para el agente.
  /// Reloj de la app (se reemplaza en tests).
  @visibleForTesting
  static DateTime Function() reloj = DateTime.now;

  /// Fecha de Odoo ("2026-12-07 11:18:38"), en hora local.
  static DateTime? fecha(Object? s) => s is String ? DateTime.tryParse(s.trim().replaceFirst(' ', 'T')) : null;

  /// "40 min", "1 h 25 min", "2 d 3 h".
  static String duracion(Duration d) {
    if (d.isNegative) return '0 min';
    if (d.inDays > 0) return '${d.inDays} d ${d.inHours % 24} h';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return h > 0 ? '$h h $m min' : '${d.inMinutes} min';
  }

  /// Duración (si terminó) o tiempo en curso (si no), calculados en la app:
  /// el modelo no sabe la hora actual.
  static Map<String, dynamic> _tiempos(Object? inicio, Object? fin) {
    final i = fecha(inicio);
    if (i == null) return const {};
    final f = fecha(fin);
    if (f != null) return f.isAfter(i) ? {'duracion': duracion(f.difference(i))} : const {};
    final ahora = reloj();
    return {
      'tiempo_en_curso': duracion(ahora.difference(i)),
      'hora_actual_equipo': '${ahora.year}-${_dos(ahora.month)}-${_dos(ahora.day)} ${_dos(ahora.hour)}:${_dos(ahora.minute)}',
    };
  }

  static String _dos(int n) => n.toString().padLeft(2, '0');

  static Map<String, dynamic> resumen(String tipo, Map<String, dynamic> d) {
    final a = _avance(tipo, d);
    final inicio = _primero(d, [
      'start_time_transfer', 'start_time_pick', 'start_time_pack', 'start_time_reception', 'start_time_orden', 'start_time',
    ]);
    final fin = _primero(d, ['end_time_transfer', 'end_time_pick', 'end_time_pack', 'end_time_reception', 'end_time_orden', 'end_time']);
    final porcentaje = a.porcentaje ??
        (a.total != null && a.total! > 0 && a.hechas != null ? (a.hechas! * 100 / a.total!) : null);
    final pendientes = a.pendientes.length;
    return {
      'tipo': tipos[tipo]?.nombre ?? tipo,
      'documento': _primero(d, ['name', 'nombre', 'picking_name']) ?? '(sin nombre)',
      if (_primero(d, ['state', 'estado', 'picking_state']) case final e?) 'estado': e,
      if (_primero(d, ['origin', 'documento_origen', 'origins', 'origin_picking_name', 'purchase_order_name']) case final o?)
        'origen': o,
      if (_primero(d, ['proveedor', 'cliente', 'contacto_name', 'contacto']) case final t?) 'tercero': t,
      if (_primero(d, ['propietario']) case final p?) 'propietario': p,
      if (_primero(d, ['responsable', 'user_name', 'responsable_name', 'validator_name']) case final r?) 'responsable': r,
      if (_primero(d, ['warehouse_name']) case final b?) 'bodega': b,
      if (a.total != null) 'total': a.total,
      if (a.hechas != null) 'procesadas': a.hechas,
      'unidad': a.unidad,
      if (porcentaje != null) 'avance_porcentaje': double.parse(porcentaje.toStringAsFixed(1)),
      if (inicio != null) 'inicio': inicio,
      if (fin != null) 'fin': fin,
      ..._tiempos(inicio, fin),
      if (_primero(d, ['fecha_creacion', 'scheduleddate', 'fecha', 'create_date']) case final c?) 'fecha': c,
      if (_primero(d, ['zona_entrega']) case final z?) 'zona_entrega': z,
      if (pendientes > 0) 'pendientes': [for (final l in a.pendientes.take(maxPendientes)) lineaDe(l)],
      if (pendientes > maxPendientes) 'pendientes_no_mostradas': pendientes - maxPendientes,
    };
  }
}
