import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/repositories/asistente_cx_repository_impl.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/producto_encontrado.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';
import 'package:wms_app/features/info_rapida/presentation/utils/info_rapida_format.dart';

void main() {
  const lista = [
    ProductoEncontrado(id: 1, nombre: 'L ISOLEUCINA'),
    ProductoEncontrado(id: 2, nombre: 'L LEUCINA'),
  ];

  test('la lista sobra si ya se consultó uno de sus productos', () {
    expect(AsistenteCxRepositoryImpl.busquedaResuelta(lista, const [ProductoInfo(id: 2, nombre: 'L LEUCINA')]), isTrue);
    expect(AsistenteCxRepositoryImpl.busquedaResuelta(lista, const [ProductoInfo(id: 9, nombre: 'Otro')]), isFalse);
    expect(AsistenteCxRepositoryImpl.busquedaResuelta(lista, const []), isFalse);
  });

  test('formatCantidad quita el ruido de punto flotante', () {
    expect(formatCantidad(0.7100000000000001), '0.71');
    expect(formatCantidad(0.1 + 0.2), '0.3');
    expect(formatCantidad(12.0), '12');
    expect(formatCantidad(1.23456), '1.2346');
    expect(formatCantidad(null), '0');
  });
}
