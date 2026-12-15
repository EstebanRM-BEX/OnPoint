import 'package:wms_app/features/asistente_cx/data/datasources/documentos_operacion.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/lista_documentos.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';

/// Documentos por responsable: los míos, los sin asignar o los de otro
/// usuario, en las operaciones donde uno se asigna como responsable.
enum FiltroResponsable { mios, sinAsignar, usuario }

class DocumentosAsignados {
  /// Operación → modalidades que tienen responsable (las multiusuario no).
  static const operaciones = <String, List<String>>{
    'recepcion': ['recepcion_individual'],
    'devolucion': ['devolucion_individual', 'devolucion_batch'],
    'picking': ['picking_pedido', 'picking_batch', 'picking_componentes_pick', 'picking_componentes_batch', 'picking_cluster'],
    'packing': ['packing_pedido', 'packing_batch', 'packing_consolidado'],
    'transferencia': ['transferencia_interna'],
    'inventario': ['conteo_fisico'],
    'expedicion': ['expedicion'],
  };

  static List<String> get tipos => [for (final l in operaciones.values) ...l];

  static FiltroResponsable filtroDe(String? v) => switch (v) {
        'sin_asignar' => FiltroResponsable.sinAsignar,
        'usuario' => FiltroResponsable.usuario,
        _ => FiltroResponsable.mios,
      };

  static int? responsableId(Map d) {
    for (final c in ['responsable_id', 'user_id']) {
      final v = d[c];
      final id = v is List && v.isNotEmpty ? v.first : v;
      final n = DocumentosOperacion.numero(id)?.toInt();
      if (n != null && n > 0) return n;
    }
    return null;
  }

  static String? responsableNombre(Map d) {
    for (final c in ['responsable', 'responsable_name', 'user_name']) {
      final t = DocumentosOperacion.texto(d[c]);
      if (t.isNotEmpty) return t;
    }
    final v = d['responsable_id'] ?? d['user_id'];
    if (v is List && v.length > 1) return DocumentosOperacion.texto(v[1]);
    return null;
  }

  static String _plano(String s) {
    const tildes = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n'};
    return s.toLowerCase().split('').map((c) => tildes[c] ?? c).join().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static List<Map<String, dynamic>> filtrar(
    List<Map<String, dynamic>> docs,
    FiltroResponsable filtro, {
    required int usuarioId,
    String usuario = '',
  }) {
    final palabras = _plano(usuario).split(' ').where((p) => p.isNotEmpty).toList();
    return docs.where((d) {
      final id = responsableId(d);
      final nombre = responsableNombre(d);
      return switch (filtro) {
        FiltroResponsable.mios => id == usuarioId,
        FiltroResponsable.sinAsignar => id == null && (nombre == null || nombre.isEmpty),
        FiltroResponsable.usuario =>
          palabras.isNotEmpty && nombre != null && palabras.every(_plano(nombre).contains),
      };
    }).toList();
  }

  /// Texto del filtro para mensajes y botones.
  static String textoFiltro(FiltroResponsable f, String usuario) => switch (f) {
        FiltroResponsable.mios => 'asignados a mí',
        FiltroResponsable.sinAsignar => 'sin asignar',
        FiltroResponsable.usuario => 'asignados a $usuario',
      };

  static String mensaje(FiltroResponsable f, String usuario, String tipo) =>
      'Documentos ${textoFiltro(f, usuario)} en ${DocumentosOperacion.tipos[tipo]!.nombre}';

  /// Lista paginada de un tipo ya filtrado.
  static ({Map<String, dynamic> respuesta, List<OpcionElegible> opciones}) pagina(
    String tipo,
    List<Map<String, dynamic>> hallados,
    FiltroResponsable filtro, {
    String usuario = '',
    int pagina = 1,
    int totalPendientes = 0,
  }) {
    final t = DocumentosOperacion.tipos[tipo]!;
    final extra = {'tipo': t.nombre, 'filtro': textoFiltro(filtro, usuario)};
    if (hallados.isEmpty) {
      return (
        respuesta: {
          ...extra,
          'total': 0,
          'total_pendientes_tipo': totalPendientes,
          'nota': 'No hay documentos pendientes de ${t.nombre} ${textoFiltro(filtro, usuario)}. '
              'Solo se ven los pendientes de las bodegas del usuario.',
        },
        opciones: const [],
      );
    }
    return ListaDocumentos.pagina(
      tipo,
      hallados,
      pagina: pagina,
      mensajeVerMas: (sig) => '${mensaje(filtro, usuario, tipo)} (página $sig)',
      detalle: (r) => [
        r['tercero'],
        r['estado'],
        if (filtro != FiltroResponsable.mios) r['responsable'] ?? 'Sin responsable',
      ],
      extra: extra,
    );
  }

  /// Botones de modalidad (operación con varias).
  static List<OpcionElegible> botones(List<String> tipos, FiltroResponsable f, String usuario) => [
        for (final t in tipos)
          OpcionElegible(titulo: DocumentosOperacion.tipos[t]!.nombre, mensaje: mensaje(f, usuario, t), tipo: TipoOpcion.modulo),
      ];

  /// Resumen de todas las operaciones: cuántos hay en cada tipo.
  static ({Map<String, dynamic> respuesta, List<OpcionElegible> opciones}) resumen(
    Map<String, int> conteos,
    Map<String, String> errores,
    FiltroResponsable f,
    String usuario,
  ) {
    final conDocs = conteos.entries.where((e) => e.value > 0).toList();
    return (
      respuesta: {
        'filtro': textoFiltro(f, usuario),
        'total': conteos.values.fold<int>(0, (a, b) => a + b),
        'por_tipo': {for (final e in conteos.entries) DocumentosOperacion.tipos[e.key]!.nombre: e.value},
        if (errores.isNotEmpty) 'no_consultados': {for (final e in errores.entries) DocumentosOperacion.tipos[e.key]!.nombre: e.value},
      },
      opciones: [
        for (final e in conDocs)
          OpcionElegible(
            titulo: DocumentosOperacion.tipos[e.key]!.nombre,
            detalle: '${e.value} ${e.value == 1 ? 'documento' : 'documentos'}',
            mensaje: mensaje(f, usuario, e.key),
            tipo: TipoOpcion.modulo,
          ),
      ],
    );
  }
}
