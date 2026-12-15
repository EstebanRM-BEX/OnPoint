import 'package:wms_app/features/asistente_cx/data/datasources/documentos_operacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/info_rapida/presentation/utils/info_rapida_format.dart';

/// Qué opciones mostrar al terminar una recepción individual, con las mismas
/// reglas del diálogo "Confirmar Recepcion" de la app:
/// - todo recibido, o `create_backorder` = never/always: un solo "Confirmar"
///   (always crea backorder, never no);
/// - con faltantes y `create_backorder` = ask: "Confirmar y crear backorder"
///   o "Confirmar sin backorder".
/// Siempre se puede "Imprimir" antes de confirmar.
///
/// Antes de terminar se revisa el responsable: si no hay, se ofrece asignarse;
/// si es otro usuario, no se deja terminar.
enum EstadoResponsable { propio, sinAsignar, otro }

class PlanTerminarRecepcion {
  final int id;
  final String documento;
  final int? bodegaId;
  final double pedidas;
  final double recibidas;
  final String politica;
  final int? responsableId;
  final String? responsable;
  final String? inicio;

  const PlanTerminarRecepcion({
    this.responsableId,
    this.responsable,
    this.inicio,
    required this.id,
    required this.documento,
    this.bodegaId,
    required this.pedidas,
    required this.recibidas,
    required this.politica,
  });

  static String? _t(dynamic v) {
    final s = DocumentosOperacion.texto(v);
    return s.isEmpty ? null : s;
  }

  static PlanTerminarRecepcion? de(Map<String, dynamic> d) {
    final id = DocumentosOperacion.numero(d['id'])?.toInt();
    if (id == null) return null;
    double suma(String lista, List<String> campos) {
      final l = d[lista];
      if (l is! List) return 0;
      var t = 0.0;
      for (final x in l) {
        if (x is! Map) continue;
        for (final c in campos) {
          final v = DocumentosOperacion.numero(x[c]);
          if (v != null) {
            t += v;
            break;
          }
        }
      }
      return t;
    }

    final recibidas = suma('lineas_recepcion_enviadas', ['quantity_done', 'quantity_separate']);
    final pedidas = DocumentosOperacion.numero(d['numero_items'])?.toDouble() ??
        (suma('lineas_recepcion', ['quantity_ordered', 'quantity_to_receive']) + recibidas);
    return PlanTerminarRecepcion(
      id: id,
      documento: _t(d['name']) ?? 'Recepción $id',
      bodegaId: DocumentosOperacion.numero(d['warehouse_id'])?.toInt(),
      pedidas: pedidas,
      recibidas: recibidas,
      politica: (_t(d['create_backorder']) ?? 'ask').toLowerCase(),
      responsableId: switch (DocumentosOperacion.numero(d['responsable_id'])?.toInt()) {
        final r? when r > 0 => r,
        _ => null,
      },
      responsable: _t(d['responsable']),
      inicio: _t(d['start_time_reception']),
    );
  }

  EstadoResponsable responsableDe(int usuarioId) => responsableId == null
      ? EstadoResponsable.sinAsignar
      : responsableId == usuarioId
          ? EstadoResponsable.propio
          : EstadoResponsable.otro;

  bool get faltante => recibidas < pedidas;
  bool get preguntaBackorder => faltante && politica != 'never' && politica != 'always';

  List<OpcionConfirmacion> get opciones => [
        const OpcionConfirmacion('imprimir', 'Imprimir', principal: false),
        if (preguntaBackorder) ...[
          const OpcionConfirmacion('backorder', 'Confirmar y crear backorder'),
          const OpcionConfirmacion('confirmar', 'Confirmar sin backorder'),
        ] else
          const OpcionConfirmacion('confirmar', 'Confirmar recepción'),
      ];

  /// crear_backorder que se manda a Odoo según el botón.
  bool backorderPara(String opcion) => switch (opcion) {
        'backorder' => true,
        _ => politica == 'always',
      };

  List<FilaConfirmacion> get filas => [
        FilaConfirmacion('Documento', documento),
        FilaConfirmacion('Recibido', '${formatCantidad(recibidas)} de ${formatCantidad(pedidas)} unidades'),
        if (faltante && politica == 'always') const FilaConfirmacion('Backorder', 'Se crea automáticamente (configuración del documento)'),
        if (faltante && politica == 'never') const FilaConfirmacion('Backorder', 'No se crea (configuración del documento)'),
      ];

  String? get aviso => !faltante
      ? null
      : recibidas == 0
          ? 'Todavía no hay cantidades recibidas enviadas al WMS.'
          : 'Usted ha procesado cantidades de productos menores que los requeridos en el movimiento original.';
}
