import 'package:equatable/equatable.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/item_detalle.dart';

enum TipoFicha { producto, ubicacion, transferencia, documento }

/// Ficha corta de un producto o una ubicación (inventario rápido): solo
/// lo necesario para confirmar que es el correcto, sin el detalle de
/// Información Rápida.
class FichaResumen extends Equatable {
  final TipoFicha tipo;
  final String titulo;
  final List<String> lineas;

  /// Etiqueta destacada (por ejemplo, "Maneja lote · 7 lotes").
  final String? etiqueta;

  /// Lista desplegable debajo de la ficha (por ejemplo, los productos de
  /// una transferencia).
  final List<ItemDetalle> items;

  const FichaResumen({
    required this.tipo,
    required this.titulo,
    this.lineas = const [],
    this.etiqueta,
    this.items = const [],
  });

  @override
  List<Object?> get props => [tipo, titulo, lineas, etiqueta, items];
}
