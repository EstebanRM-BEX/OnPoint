import 'package:wms_app/features/asistente_cx/data/datasources/documentos_operacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';

/// Página de documentos para el agente y su lista para tocar (con barra de
/// avance y "Ver más"). La usan los pedidos de un cliente y los documentos
/// asignados.
class ListaDocumentos {
  static const porPagina = 10;

  static ({Map<String, dynamic> respuesta, List<OpcionElegible> opciones}) pagina(
    String tipo,
    List<Map<String, dynamic>> hallados, {
    required int pagina,
    required String Function(int siguiente) mensajeVerMas,
    required List<String?> Function(Map<String, dynamic> resumen) detalle,
    Map<String, dynamic> extra = const {},
  }) {
    final t = DocumentosOperacion.tipos[tipo]!;
    final paginas = (hallados.length + porPagina - 1) ~/ porPagina;
    final p = pagina.clamp(1, paginas < 1 ? 1 : paginas);
    final desde = (p - 1) * porPagina;
    final hasta = (desde + porPagina).clamp(0, hallados.length);
    final resumenes = [for (final d in hallados.sublist(desde, hasta)) DocumentosOperacion.resumen(tipo, d)];
    final restantes = hallados.length - hasta;
    return (
      respuesta: {
        ...extra,
        'total': hallados.length,
        'pagina': p,
        'paginas': paginas,
        'mostrados': '${desde + 1}-$hasta',
        if (restantes > 0) 'restantes': restantes,
        'documentos': [
          for (final r in resumenes)
            {
              for (final k in ['documento', 'tercero', 'estado', 'origen', 'responsable', 'avance_porcentaje', 'fecha'])
                if (r[k] != null) k: r[k],
            },
        ],
      },
      opciones: [
        for (final r in resumenes)
          OpcionElegible(
            titulo: '${r['documento']}',
            detalle: detalle(r).whereType<String>().where((s) => s.isNotEmpty).join(' · '),
            mensaje: 'Consulta el documento ${r['documento']} (${t.nombre})',
            tipo: TipoOpcion.pedido,
            avance: (r['avance_porcentaje'] as num?)?.toDouble(),
          ),
        if (restantes > 0)
          OpcionElegible(
            titulo: 'Ver más ($restantes restantes)',
            mensaje: mensajeVerMas(p + 1),
            tipo: TipoOpcion.verMas,
          ),
      ],
    );
  }
}
