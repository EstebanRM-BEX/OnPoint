import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/src/presentation/views/recepcion/filtros_devolucion/datos_devolucion_mappers.dart';
import 'package:wms_app/src/presentation/views/recepcion/filtros_devolucion/filtros_devolucion.dart';
import 'package:wms_app/src/presentation/views/recepcion/models/recepcion_response_batch_model.dart';
import 'package:wms_app/src/presentation/views/recepcion/models/recepcion_response_model.dart';

void main() {
  final lista = [
    ResultEntrada(
      id: 1,
      name: 'DEV/001',
      priority: '0',
      fechaCreacion: '2026-11-03 10:00:00',
      proveedor: 'Almacén Génesis',
      propietario: 'Acme',
      responsableId: 7,
      purchaseOrderName: 'OC-1',
      backorderId: 0,
    ),
    ResultEntrada(
      id: 2,
      name: 'DEV/002',
      priority: '1',
      fechaCreacion: '2026-11-01 10:00:00',
      origin: 'SO-9',
      responsableId: 0,
      purchaseOrderName: 'OC-1',
      backorderId: 0,
    ),
    ResultEntrada(
      id: 3,
      name: 'DEV/003',
      priority: '0',
      fechaCreacion: '2026-11-05 10:00:00',
      backorderId: 4,
      backorderName: 'DEV/000',
    ),
  ];

  List<int?> ids(FiltrosDevolucion filtros, {int userId = 7}) =>
      filtrarYOrdenarDevoluciones(
        lista,
        filtros: filtros,
        userId: userId,
        leer: datosDeDevolucion,
      ).map((e) => e.id).toList();

  test('por defecto: prioridad alta primero y luego la más reciente', () {
    expect(ids(const FiltrosDevolucion()), [2, 3, 1]);
  });

  test('orden por fecha, nombre y backorder', () {
    const base = FiltrosDevolucion.ninguno;
    expect(ids(base.alternarOrden(OrdenDevolucion.fecha, true)), [2, 1, 3]);
    expect(ids(base.alternarOrden(OrdenDevolucion.nombre, false)), [3, 2, 1]);
    expect(ids(base.alternarOrden(OrdenDevolucion.backorder, false)).first, 3);
  });

  test('alternar el criterio activo lo quita', () {
    final sinPrioridad = const FiltrosDevolucion().alternarOrden(
      OrdenDevolucion.prioridad,
      false,
    );
    expect(sinPrioridad.activo, isFalse);
  });

  test('mis devoluciones y propietario', () {
    expect(ids(const FiltrosDevolucion(soloMias: true)), [1]);
    // Sin usuario conocido no se muestran las que no tienen responsable.
    expect(ids(const FiltrosDevolucion(soloMias: true), userId: 0), isEmpty);
    expect(ids(const FiltrosDevolucion(propietario: 'Acme')), [1]);
    expect(propietariosDe(lista, datosDeDevolucion), ['Acme']);
  });

  test('búsqueda sin tildes y por origen', () {
    List<int?> buscar(String q) => buscarDevoluciones(
      lista,
      q,
      datosDeDevolucion,
    ).map((e) => e.id).toList();

    expect(buscar('genesis'), [1]);
    expect(buscar('so-9'), [2]);
    expect(buscar('acme'), [1]);
    expect(buscar(''), [1, 2, 3]);
  });

  test('escaneo: nombre exacto, código compartido y no encontrado', () {
    List<int?> escanear(String v) => coincidenciasDeEscaneo(
      lista,
      v,
      datosDeDevolucion,
    ).map((e) => e.id).toList();

    expect(escanear('dev/002'), [2]);
    expect(escanear('OC-1'), [1, 2]);
    expect(escanear('DEV/00'), isEmpty);
  });

  test('batch: campos false de Odoo no cuentan', () {
    final datos = datosDeDevolucionBatch(
      ReceptionBatch(name: 'BATCH/1', proveedor: null, priority: '1'),
    );
    expect(datos.prioridad, '1');
    expect(datos.tieneBackorder, isFalse);
  });
}
