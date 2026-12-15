import 'package:equatable/equatable.dart';

/// Opción que el usuario puede tocar en el chat (por ejemplo, un lote).
/// Al tocarla se le envía [mensaje] al agente.
/// Cómo se dibuja la opción: código (lotes, documentos), pedido (con barra de
/// avance), módulo a elegir o "ver más".
enum TipoOpcion { codigo, pedido, modulo, verMas, abrir }

class OpcionElegible extends Equatable {
  final String titulo;
  final String? detalle;
  final String mensaje;
  final TipoOpcion tipo;

  /// Avance del pedido, de 0 a 100.
  final double? avance;

  const OpcionElegible({
    required this.titulo,
    this.detalle,
    required this.mensaje,
    this.tipo = TipoOpcion.codigo,
    this.avance,
  });

  @override
  List<Object?> get props => [titulo, detalle, mensaje, tipo, avance];
}
