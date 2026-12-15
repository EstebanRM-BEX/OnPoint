import 'package:equatable/equatable.dart';

/// Producto que devolvió la búsqueda por nombre, referencia o código.
class ProductoEncontrado extends Equatable {
  final int id;
  final String nombre;
  final String? referencia;
  final String? codigoBarras;
  final double? cantidadDisponible;
  final String? unidad;

  const ProductoEncontrado({
    required this.id,
    required this.nombre,
    this.referencia,
    this.codigoBarras,
    this.cantidadDisponible,
    this.unidad,
  });

  factory ProductoEncontrado.fromMap(Map<String, dynamic> m) => ProductoEncontrado(
        id: (m['id'] as num).toInt(),
        nombre: '${m['nombre'] ?? ''}',
        referencia: m['referencia'] as String?,
        codigoBarras: m['codigo_barras'] as String?,
        cantidadDisponible: (m['cantidad_disponible'] as num?)?.toDouble(),
        unidad: m['unidad'] as String?,
      );

  @override
  List<Object?> get props => [id, nombre, referencia, codigoBarras, cantidadDisponible, unidad];
}
