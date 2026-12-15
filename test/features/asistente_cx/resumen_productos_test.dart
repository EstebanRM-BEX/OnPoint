import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/resumen_productos_data_source.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_product/product_inventario_table.dart';

void main() {
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(ProductInventarioTable.createTable());
    var id = 0;
    Future<void> q(int producto, String cat, String ubic, int loc, String uom, double cant, {String tracking = 'none'}) =>
        db.insert(ProductInventarioTable.tableName, {
          'id': ++id,
          'product_id': producto,
          'category': cat,
          'location_name': ubic,
          'location_id': loc,
          'uom': uom,
          'quantity': cant,
          'tracking': tracking,
        });
    await q(1, 'MATERIAS PRIMAS', 'M0/Existencias/R02N04P06', 10, 'KIL', 0.1, tracking: 'lot');
    await q(1, 'MATERIAS PRIMAS', 'M0/Existencias/R01N01P01', 11, 'KIL', 2, tracking: 'lot');
    await q(2, 'MATERIAS PRIMAS', 'M0/Existencias/R01N01P01', 11, 'KIL', 5);
    await q(3, 'ENVASES', 'M0/Existencias/R02N04P06', 10, 'UND', 100);
  });

  tearDown(() => db.close());

  ResumenProductosDataSource ds({bool alDia = true}) => ResumenProductosDataSource(
        db: () async => db,
        sincronizar: () async => alDia,
        ultimaSync: () async => '2026-12-05 23:19:28',
      );

  test('cuenta productos distintos, categorías y unidades', () async {
    final r = await ds().resumir();
    expect(r['total_productos'], 3);
    expect(r['registros_de_stock'], 4);
    expect(r['ubicaciones_con_stock'], 2);
    expect(r['productos_con_lote'], 1);
    expect(r['total_categorias'], 2);
    expect(r['por_categoria'], [
      {'categoria': 'MATERIAS PRIMAS', 'productos': 2},
      {'categoria': 'ENVASES', 'productos': 1},
    ]);
    expect(r['por_unidad'], [
      {'unidad': 'KIL', 'productos': 2, 'cantidad': 7.1},
      {'unidad': 'UND', 'productos': 1, 'cantidad': 100.0},
    ]);
    expect(r.containsKey('nota'), isFalse);
  });

  test('filtra por categoría y ubicación', () async {
    expect((await ds().resumir(categoria: 'envase'))['total_productos'], 1);
    expect((await ds().resumir(ubicacion: 'R02N04'))['total_productos'], 2);
    expect((await ds().resumir(categoria: 'materias', ubicacion: 'R01N01'))['total_productos'], 2);
  });

  test('si no pudo sincronizar, avisa la fecha de los datos', () async {
    final r = await ds(alDia: false).resumir();
    expect(r['total_productos'], 3);
    expect(r['nota'], contains('2026-12-05'));
  });

  test('sin coincidencias devuelve cero', () async {
    final r = await ds().resumir(categoria: 'no existe');
    expect(r['total_productos'], 0);
    expect(r['filtro_categoria'], 'no existe');
  });
}
