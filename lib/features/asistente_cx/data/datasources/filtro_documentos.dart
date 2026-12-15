import 'package:wms_app/features/asistente_cx/data/datasources/documentos_asignados.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/documentos_operacion.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/lista_documentos.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';

/// Búsqueda y filtros de documentos pendientes para el asistente
/// (herramienta `buscar_documentos`), sobre los listados de cada modalidad.
class FiltroDocumentos {
  static const operaciones = <String, ({String nombre, List<String> modalidades})>{
    'picking': (nombre: 'pickings', modalidades: [
      'picking_pedido', 'picking_batch', 'picking_componentes_batch', 'picking_componentes_pick', 'picking_cluster',
    ]),
    'packing': (nombre: 'packings', modalidades: ['packing_pedido', 'packing_batch', 'packing_consolidado']),
    'recepcion': (nombre: 'recepciones', modalidades: ['recepcion_individual', 'recepcion_multiusuario']),
    'devolucion': (nombre: 'devoluciones', modalidades: ['devolucion_individual', 'devolucion_batch']),
    'transferencia': (nombre: 'transferencias', modalidades: ['transferencia_interna', 'transferencia_multiusuario']),
    'inventario': (nombre: 'conteos', modalidades: ['conteo_fisico']),
  };

  /// Sesiones multiusuario: no tienen un responsable único.
  static const sinResponsable = {'recepcion_multiusuario', 'transferencia_multiusuario'};

  static String? operacionDe(String modalidad) {
    for (final e in operaciones.entries) {
      if (e.value.modalidades.contains(modalidad)) return e.key;
    }
    return null;
  }

  static bool conFiltroResponsable(Map<String, dynamic> a) {
    final r = '${a['responsable'] ?? ''}'.trim();
    return r.isNotEmpty && r != 'todos';
  }

  static const _claves = ['texto', 'responsable', 'usuario', 'tercero', 'zona', 'bodega', 'estado', 'orden'];

  static String _plano(String s) {
    const t = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n'};
    return s.toLowerCase().split('').map((c) => t[c] ?? c).join().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String estadoDe(Map<String, dynamic> resumen) {
    final p = (resumen['avance_porcentaje'] as num?) ?? 0;
    if (p >= 100) return 'completo';
    if (p > 0 || resumen['inicio'] != null) return 'en_proceso';
    return 'sin_empezar';
  }

  static List<Map<String, dynamic>> filtrar(
    String tipo,
    List<Map<String, dynamic>> docs,
    Map<String, dynamic> a,
    int usuarioId,
  ) {
    String? txt(String k) => a[k] == null || '${a[k]}'.trim().isEmpty ? null : '${a[k]}'.trim();
    bool contiene(Object? campo, String? f) => f == null || _plano('${campo ?? ''}').contains(_plano(f));
    var r = docs;
    if (txt('texto') case final t?) r = DocumentosOperacion.buscar(r, t);
    switch (txt('responsable')) {
      case 'mios':
        r = DocumentosAsignados.filtrar(r, FiltroResponsable.mios, usuarioId: usuarioId);
      case 'sin_asignar':
        r = DocumentosAsignados.filtrar(r, FiltroResponsable.sinAsignar, usuarioId: usuarioId);
      case 'usuario':
        r = DocumentosAsignados.filtrar(r, FiltroResponsable.usuario, usuarioId: usuarioId, usuario: txt('usuario') ?? '');
    }
    final conResumen = [
      for (final d in r) (d, DocumentosOperacion.resumen(tipo, d)),
    ].where((x) {
      final s = x.$2;
      return contiene(s['tercero'], txt('tercero')) &&
          contiene(s['zona_entrega'], txt('zona')) &&
          contiene(s['bodega'], txt('bodega')) &&
          (txt('estado') == null || estadoDe(s) == txt('estado'));
    }).toList();
    switch (txt('orden')) {
      case 'avance':
        conResumen.sort((x, y) => ((y.$2['avance_porcentaje'] as num?) ?? 0).compareTo((x.$2['avance_porcentaje'] as num?) ?? 0));
      case 'fecha':
        conResumen.sort((x, y) => '${y.$2['fecha'] ?? ''}'.compareTo('${x.$2['fecha'] ?? ''}'));
    }
    return [for (final x in conResumen) x.$1];
  }

  static Map<String, int> porEstado(String tipo, List<Map<String, dynamic>> docs) {
    final m = <String, int>{};
    for (final d in docs) {
      m.update(estadoDe(DocumentosOperacion.resumen(tipo, d)), (n) => n + 1, ifAbsent: () => 1);
    }
    return m;
  }

  static String _textoFiltros(Map<String, dynamic> a) => [
        for (final k in _claves)
          if (a[k] != null && '${a[k]}'.trim().isNotEmpty) '$k: ${a[k]}',
      ].join(', ');

  /// Lista de una modalidad con avance (10 por página).
  static ({Map<String, dynamic> respuesta, List<OpcionElegible> opciones}) pagina(
    String tipo,
    List<Map<String, dynamic>> hallados,
    Map<String, dynamic> a, {
    required int totalPendientes,
  }) {
    final nombre = DocumentosOperacion.tipos[tipo]!.nombre;
    final filtros = _textoFiltros(a);
    return ListaDocumentos.pagina(
      tipo,
      hallados,
      pagina: (a['pagina'] as num?)?.toInt() ?? 1,
      mensajeVerMas: (p) => 'Buscar ${operaciones[operacionDe(tipo)]?.nombre ?? 'documentos'} en $nombre${filtros.isEmpty ? '' : ' ($filtros)'}, página $p',
      detalle: (r) => [r['tercero'] as String?, r['responsable'] as String? ?? 'Sin asignar', r['zona_entrega'] as String?],
      extra: {
        'modalidad': nombre,
        'pendientes_en_total': totalPendientes,
        'por_estado': porEstado(tipo, hallados),
        if (filtros.isNotEmpty) 'filtros': filtros,
        'nota': hallados.isEmpty
            ? 'Ningún picking pendiente cumple los filtros. Los terminados no aparecen.'
            : 'La app muestra la lista con avance; tocar uno abre su detalle. No repitas toda la lista.',
        if (sinResponsable.contains(tipo) && conFiltroResponsable(a))
          'aviso': 'Las sesiones multiusuario no tienen un responsable único: el filtro de responsable no aplica.',
      },
    );
  }

  /// Resumen por modalidad (sin modalidad elegida): cuántos cumplen los
  /// filtros en cada una, con un botón por modalidad.
  static ({Map<String, dynamic> respuesta, List<OpcionElegible> opciones}) resumen(
    String operacion,
    Map<String, int> conteos,
    Map<String, String> errores,
    Map<String, dynamic> a, {
    List<String> omitidas = const [],
  }) {
    final filtros = _textoFiltros(a);
    final op = operaciones[operacion]!.nombre;
    return (
      respuesta: {
        'total': conteos.values.fold<int>(0, (s, n) => s + n),
        'por_modalidad': {for (final e in conteos.entries) DocumentosOperacion.tipos[e.key]!.nombre: e.value},
        if (errores.isNotEmpty)
          'no_consultadas': {for (final e in errores.entries) DocumentosOperacion.tipos[e.key]!.nombre: e.value},
        if (filtros.isNotEmpty) 'filtros': filtros,
        if (omitidas.isNotEmpty)
          'omitidas': '${omitidas.map((t) => DocumentosOperacion.tipos[t]!.nombre).join(', ')}: sin responsable único, no aplica el filtro de responsable.',
        'nota': 'La app muestra un botón por modalidad con resultados; di el total y el reparto en una frase.',
      },
      opciones: [
        for (final e in conteos.entries)
          if (e.value > 0)
            OpcionElegible(
              titulo: DocumentosOperacion.tipos[e.key]!.nombre,
              detalle: '${e.value} pendiente(s)',
              mensaje: 'Buscar $op en ${DocumentosOperacion.tipos[e.key]!.nombre}${filtros.isEmpty ? '' : ' ($filtros)'}',
              tipo: TipoOpcion.modulo,
            ),
      ],
    );
  }
}
