import 'package:equatable/equatable.dart';

/// Elemento de una lista en el chat (por ejemplo, un producto de una
/// transferencia): título, líneas de detalle y cantidad destacada.
class ItemDetalle extends Equatable {
  final String titulo;
  final List<String> lineas;

  /// Cantidad con su unidad ("2 KIL"), alineada a la derecha.
  final String? cantidad;

  const ItemDetalle(this.titulo, this.lineas, {this.cantidad});

  @override
  List<Object?> get props => [titulo, lineas, cantidad];
}
