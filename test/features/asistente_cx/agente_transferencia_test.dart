import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_transferencia.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/local/transferencia_borrador_db.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';

class _OdooFalso implements PuertoTransferencia {
  String dueno = 'u1@odoo';
  double stock = 10;
  Map<String, dynamic>? enviado;
  ErrorTransferencia? fallaCrear;
  final validaciones = <double>[];
  List<ExistenciaUbicacion> existencias = const [];
  Map<int, double> disponiblePorProducto = {};

  @override
  Future<String> duenoTransferencia() async => dueno;
  @override
  Future<int> operarioTransferencia() async => 7;
  @override
  Future<UbicacionBorrador> ubicacionTransferencia(int id) async =>
      UbicacionBorrador(id: id, nombre: 'M0/Existencias/R0$id', almacenId: 1, almacen: 'Aurofarma');
  @override
  Future<ProductoTransferencia> productoTransferencia(int id) async => ProductoTransferencia(
        nombre: id == 1 ? 'POLISORBATO 80' : 'ENVASE',
        referencia: '22105$id',
        codigoBarras: '22105$id',
        unidad: id == 1 ? 'KIL' : 'UND',
        manejaLote: id == 1,
      );
  @override
  Future<LoteTransferencia?> loteTransferencia(int productId, int loteId) async =>
      loteId == 55 ? const LoteTransferencia('260113Z018795', vence: '2028-01-13') : null;
  @override
  Future<StockTransferencia> validarStockTransferencia({
    required int productId,
    required int ubicacionId,
    required int loteId,
    required double cantidad,
  }) async {
    validaciones.add(cantidad);
    final d = disponiblePorProducto[productId] ?? stock;
    return StockTransferencia(suficiente: cantidad <= d, disponible: d);
  }

  @override
  Future<List<ExistenciaUbicacion>> existenciasUbicacion(int id) async => existencias;

  @override
  Future<Map<String, dynamic>> crearTransferencia(Map<String, dynamic> params) async {
    if (fallaCrear != null) throw fallaCrear!;
    enviado = params;
    return {'code': 200, 'transferencia_id': 99, 'nombre_transferencia': 'M0/INT/00042', 'total_items': 2};
  }
}

void main() {
  late _OdooFalso odoo;
  late AgenteTransferencia t;
  late Database db;
  SolicitudConfirmacion? pedida;
  var respuesta = true;

  Future<bool> confirmar(SolicitudConfirmacion s) async {
    pedida = s;
    return respuesta;
  }

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await TransferenciaBorradorDb.crearEsquema(db);
    odoo = _OdooFalso();
    t = AgenteTransferencia(odoo, db: TransferenciaBorradorDb(abrir: () async => db));
    pedida = null;
    respuesta = true;
  });

  tearDown(() => db.close());

  Future<Map<String, dynamic>> run(String n, [Map<String, dynamic> a = const {}]) async =>
      (await t.ejecutar(n, a, confirmar)).respuesta;

  Future<void> armar() async {
    await run('transferencia_ubicacion', {'tipo': 'origen', 'location_id': 1});
    await run('transferencia_ubicacion', {'tipo': 'destino', 'location_id': 8});
    await run('transferencia_agregar', {'product_id': 1, 'lot_id': 55, 'cantidad': 2});
    await run('transferencia_agregar', {'product_id': 2, 'cantidad': '3,5'});
  }

  test('sin borrador, estado vacío y falta todo', () async {
    final r = await run('transferencia_estado');
    expect(r['hay_borrador'], false);
    expect(r['falta'], ['origen', 'destino', 'productos']);
  });

  test('arma, confirma con detalle y crea; luego limpia el borrador', () async {
    await armar();
    final r = await run('transferencia_crear');
    expect(r['creada'], true);
    expect(r['nombre'], 'M0/INT/00042');
    expect(pedida!.items, hasLength(2));
    expect(pedida!.items.first.lineas, contains('Lote: 260113Z018795 · Vence 2028-01-13'));
    expect(pedida!.filas.map((f) => f.valor), containsAll(['M0/Existencias/R01', 'M0/Existencias/R08', '2']));
    final e = odoo.enviado!;
    expect(e['id_ubicacion_origen'], 1);
    expect(e['id_ubicacion_destino'], 8);
    expect(e['id_almacen'], 1);
    expect(e['id_operario'], 7);
    expect((e['list_items'] as List).map((i) => [i['id_producto'], i['id_lote'], i['cantidad_enviada']]), [
      [1, 55, 2.0],
      [2, 0, 3.5],
    ]);
    expect((await run('transferencia_estado'))['hay_borrador'], false);
  });

  test('el borrador sobrevive: otra instancia lo lee', () async {
    await armar();
    final otro = AgenteTransferencia(odoo, db: TransferenciaBorradorDb(abrir: () async => db));
    final r = (await otro.ejecutar('transferencia_estado', const {}, confirmar)).respuesta;
    expect(r['total_productos'], 2);
  });

  test('valida stock con lo ya agregado del mismo producto y lote, y suma', () async {
    await armar();
    var r = await run('transferencia_agregar', {'product_id': 1, 'lot_id': 55, 'cantidad': 9});
    expect(r['error'], contains('No hay stock suficiente'));
    expect(r['error'], contains('Disponible: 10'));
    expect(odoo.validaciones.last, 11);
    r = await run('transferencia_agregar', {'product_id': 1, 'lot_id': 55, 'cantidad': 8});
    expect(r['agregado'], true);
    expect(r['total_productos'], 2);
    expect((r['productos'] as List).first['cantidad'], 10.0);
  });

  test('reglas: lote obligatorio, origen antes de agregar, origen != destino', () async {
    expect((await run('transferencia_agregar', {'product_id': 2, 'cantidad': 1}))['error'], contains('origen'));
    await run('transferencia_ubicacion', {'tipo': 'origen', 'location_id': 1});
    expect((await run('transferencia_ubicacion', {'tipo': 'destino', 'location_id': 1}))['error'], contains('misma'));
    expect((await run('transferencia_agregar', {'product_id': 1, 'cantidad': 1}))['error'], contains('lote'));
    expect((await run('transferencia_agregar', {'product_id': 1, 'lot_id': 9, 'cantidad': 1}))['error'], contains('no es de este producto'));
    expect((await run('transferencia_agregar', {'product_id': 2, 'cantidad': 0}))['error'], contains('mayor que 0'));
  });

  test('no cambia el origen con productos; sí el destino', () async {
    await armar();
    expect((await run('transferencia_ubicacion', {'tipo': 'origen', 'location_id': 3}))['error'], contains('quitarlos'));
    final r = await run('transferencia_ubicacion', {'tipo': 'destino', 'location_id': 4});
    expect((r['destino'] as Map)['id'], 4);
  });

  test('cancelar la confirmación o fallar deja la lista guardada', () async {
    await armar();
    respuesta = false;
    expect((await run('transferencia_crear'))['cancelado'], true);
    respuesta = true;
    odoo.fallaCrear = const ErrorTransferencia('Odoo tardó demasiado.', incierto: true);
    expect((await run('transferencia_crear'))['error'], contains('revisa en el WMS'));
    expect((await run('transferencia_estado'))['total_productos'], 2);
  });

  test('quitar y descartar', () async {
    await armar();
    final items = (await run('transferencia_estado'))['productos'] as List;
    final r = await run('transferencia_quitar', {'item_id': items.first['item_id']});
    expect(r['quitado'], true);
    expect(r['total_productos'], 1);
    expect((await run('transferencia_descartar'))['descartado'], true);
    expect(pedida!.titulo, 'Descartar transferencia');
    expect((await run('transferencia_estado'))['hay_borrador'], false);
  });

  test('el borrador de otro usuario se descarta', () async {
    await armar();
    odoo.dueno = 'u2@odoo';
    expect((await run('transferencia_estado'))['hay_borrador'], false);
  });

  test('crear incompleta devuelve lo que falta', () async {
    await run('transferencia_ubicacion', {'tipo': 'origen', 'location_id': 1});
    final r = await run('transferencia_crear');
    expect(r['error'], contains('incompleta'));
    expect(r['falta'], ['destino', 'productos']);
    expect(pedida, isNull);
  });

  group('reubicar (cargar todo el origen)', () {
    const caja1 = ExistenciaUbicacion(productId: 1, producto: 'POLISORBATO 80', loteId: 55, lote: 'L55', cantidad: 2, unidad: 'KIL', idPropietario: 3);
    const caja2 = ExistenciaUbicacion(productId: 1, producto: 'POLISORBATO 80', loteId: 55, lote: 'L55', cantidad: 1.5, unidad: 'KIL', idPropietario: 3);
    const envase = ExistenciaUbicacion(productId: 2, producto: 'ENVASE', cantidad: 40, unidad: 'UND');
    const reservado = ExistenciaUbicacion(productId: 4, producto: 'TAPA', cantidad: 5, unidad: 'UND');

    test('agrupa cajas, mueve lo disponible y omite lo reservado', () async {
      odoo.existencias = const [caja1, caja2, envase, reservado];
      odoo.stock = 1000;
      odoo.disponiblePorProducto = {2: 30, 4: 0};
      await run('transferencia_ubicacion', {'tipo': 'origen', 'location_id': 1});
      final r = await run('transferencia_cargar_origen');
      expect(r['cargados'], 2);
      final prods = r['productos'] as List;
      expect(prods.map((p) => [p['producto'], p['cantidad']]), [
        ['POLISORBATO 80', 3.5],
        ['ENVASE', 30.0],
      ]);
      expect((r['omitidos_o_parciales'] as List), hasLength(2));
      final ficha = (await t.ejecutar('transferencia_estado', const {}, confirmar)).ficha!;
      expect(ficha.items.map((i) => [i.titulo, i.cantidad]), [
        ['POLISORBATO 80', '3.5 KIL'],
        ['ENVASE', '30 UND'],
      ]);

      await run('transferencia_ubicacion', {'tipo': 'destino', 'location_id': 8});
      expect((await run('transferencia_crear'))['creada'], true);
      final items = odoo.enviado!['list_items'] as List;
      expect(items.first['id_propietario'], 3);
      expect(items.first['id_lote'], 55);
    });

    test('no pisa una lista con productos sin reemplazar: true', () async {
      odoo.existencias = const [envase];
      await armar();
      expect((await run('transferencia_cargar_origen'))['error'], contains('reemplazar'));
      expect((await run('transferencia_estado'))['total_productos'], 2);
      final r = await run('transferencia_cargar_origen', {'reemplazar': true});
      expect(r['cargados'], 1);
      expect(r['total_productos'], 1);
    });

    test('ubicación vacía o todo reservado', () async {
      await run('transferencia_ubicacion', {'tipo': 'origen', 'location_id': 1});
      odoo.existencias = const [];
      expect((await run('transferencia_cargar_origen'))['error'], contains('no tiene productos'));
      odoo.existencias = const [reservado];
      odoo.disponiblePorProducto = {4: 0};
      expect((await run('transferencia_cargar_origen'))['error'], contains('reservado'));
      expect((await run('transferencia_estado'))['total_productos'], 0);
    });
  });
}
