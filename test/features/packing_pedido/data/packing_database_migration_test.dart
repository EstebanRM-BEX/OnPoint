import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wms_app/features/packing_pedido/data/datasources/local/packing_pedido_database.dart';

/// La migración a v4 repetía `ADD COLUMN consolidado_wms` aunque la columna
/// ya existiera ("duplicate column"): la base no abría y cada consulta de
/// packing mostraba el error en un diálogo.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<String> path() async =>
      p.join(await getDatabasesPath(), PackingPedidoDatabase.fileName);

  setUp(() async => deleteDatabase(await path()));
  tearDown(() async => deleteDatabase(await path()));

  Future<List<String>> columnas(Database db, String t) async =>
      (await db.rawQuery('PRAGMA table_info($t)'))
          .map((c) => c['name'] as String)
          .toList();

  test('v3 que ya tiene consolidado_wms abre sin "duplicate column"', () async {
    // Base v3 con el esquema actual (incluye consolidado_wms).
    final v3 = await openDatabase(
      await path(),
      version: 3,
      onCreate: (db, _) => PackingPedidoDatabase.createSchema(db),
    );
    await v3.close();

    final db = await PackingPedidoDatabase().database;

    expect(await db.getVersion(), PackingPedidoDatabase.version);
    expect(await columnas(db, PackingPedidoDatabase.tPedidos),
        contains('consolidado_wms'));
    await db.close();
  });

  test('v3 sin consolidado_wms la agrega', () async {
    final v3 = await openDatabase(
      await path(),
      version: 3,
      onCreate: (db, _) async {
        await PackingPedidoDatabase.createSchema(db);
        await db.execute(
          'ALTER TABLE ${PackingPedidoDatabase.tPedidos} '
          'DROP COLUMN consolidado_wms',
        );
      },
    );
    expect(await columnas(v3, PackingPedidoDatabase.tPedidos),
        isNot(contains('consolidado_wms')));
    await v3.close();

    final db = await PackingPedidoDatabase().database;

    expect(await columnas(db, PackingPedidoDatabase.tPedidos),
        contains('consolidado_wms'));
    await db.close();
  });
}
