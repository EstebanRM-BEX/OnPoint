import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/ubicacion_cercana.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';

UbicacionProducto u(int id, String nombre, double disp, {int almacen = 1, String? lote}) =>
    UbicacionProducto(idUbicacion: id, ubicacion: nombre, cantidadMano: disp, idAlmacen: almacen, lote: lote);

void main() {
  const origen = 'M0/Existencias/R02N04P06';

  test('ordena por rack, luego nivel, luego posición', () {
    final r = UbicacionCercana.ordenar(origen, 1, [
      u(1, 'M0/Existencias/R05N01P01', 3),
      u(2, 'M0/Existencias/R02N01P06', 3),
      u(3, 'M0/Existencias/R02N04P09', 3),
      u(4, 'M0/Existencias/R03N04P06', 3),
      u(5, 'M0/Existencias/R02N04P05', 3),
    ]);
    expect(r.map((c) => c.id), [5, 3, 2, 4, 1]);
  });

  test('sin disponible, otra bodega o nombre distinto: fuera o al final', () {
    final r = UbicacionCercana.ordenar(origen, 1, [
      u(1, 'M0/Existencias/R02N04P07', 0),
      u(2, 'M0/Existencias/R02N04P08', 5, almacen: 2),
      u(3, 'M0/Recepcion', 5),
      u(4, 'M0/Existencias/R09N09P09', 5),
      u(5, 'M1/Existencias/R02N04P06', 5),
    ]);
    expect(r.map((c) => c.id), [4, 5, 3]);
  });

  test('suma los lotes de una misma ubicación', () {
    final r = UbicacionCercana.ordenar(origen, 1, [
      u(1, 'M0/Existencias/R02N04P07', 2, lote: 'A'),
      u(1, 'M0/Existencias/R02N04P07', 3, lote: 'B'),
    ]);
    expect(r.single.disponible, 5);
    expect(r.single.lineas, hasLength(2));
  });
}
