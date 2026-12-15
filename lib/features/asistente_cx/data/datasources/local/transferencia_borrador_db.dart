import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Ubicación de origen o destino del borrador.
class UbicacionBorrador {
  final int id;
  final String nombre;
  final int almacenId;
  final String? almacen;
  const UbicacionBorrador({required this.id, required this.nombre, this.almacenId = 0, this.almacen});

  Map<String, dynamic> aMapa() => {'id': id, 'nombre': nombre, if (almacen != null) 'almacen': almacen};
}

/// Producto agregado a la transferencia en armado.
class ItemBorrador {
  final int id;
  final int productId;
  final String producto;
  final String? referencia;
  final String? codigoBarras;
  final int loteId;
  final String? lote;
  final String? vence;
  final double cantidad;
  final String? unidad;
  final int idPropietario;

  /// Segundos desde el inicio de la transferencia hasta que se agregó (`time_line`).
  final int segundos;

  const ItemBorrador({
    this.id = 0,
    required this.productId,
    required this.producto,
    this.referencia,
    this.codigoBarras,
    this.loteId = 0,
    this.lote,
    this.vence,
    required this.cantidad,
    this.unidad,
    this.idPropietario = 0,
    this.segundos = 0,
  });

  Map<String, dynamic> aFila() => {
        'product_id': productId,
        'producto': producto,
        'referencia': referencia,
        'codigo_barras': codigoBarras,
        'lote_id': loteId,
        'lote': lote,
        'vence': vence,
        'cantidad': cantidad,
        'unidad': unidad,
        'id_propietario': idPropietario,
        'segundos': segundos,
      };

  factory ItemBorrador.deFila(Map<String, Object?> f) => ItemBorrador(
        id: f['id'] as int,
        productId: f['product_id'] as int,
        producto: '${f['producto']}',
        referencia: f['referencia'] as String?,
        codigoBarras: f['codigo_barras'] as String?,
        loteId: (f['lote_id'] as int?) ?? 0,
        lote: f['lote'] as String?,
        vence: f['vence'] as String?,
        cantidad: (f['cantidad'] as num).toDouble(),
        unidad: f['unidad'] as String?,
        idPropietario: (f['id_propietario'] as int?) ?? 0,
        segundos: (f['segundos'] as int?) ?? 0,
      );
}

/// Transferencia que el usuario arma con el asistente.
class Borrador {
  final UbicacionBorrador? origen;
  final UbicacionBorrador? destino;
  final DateTime inicio;
  final List<ItemBorrador> items;
  const Borrador({this.origen, this.destino, required this.inicio, this.items = const []});

  bool get vacio => origen == null && destino == null && items.isEmpty;
}

/// Base propia del asistente (archivo aparte de la base principal) donde
/// vive la transferencia en armado: así no se pierde si se cierra la app.
/// Hay un solo borrador por equipo, marcado con el usuario y la empresa: si
/// otro usuario abre el asistente, el borrador viejo se descarta.
class TransferenciaBorradorDb {
  static const fileName = 'asistente_transferencia.db';
  static const version = 1;
  static const tBorrador = 'borrador';
  static const tItems = 'items';

  final Future<Database> Function() _abrir;
  final DateTime Function() _ahora;
  Future<Database>? _db;

  TransferenciaBorradorDb({Future<Database> Function()? abrir, DateTime Function()? ahora})
      : _abrir = abrir ?? _abrirArchivo,
        _ahora = ahora ?? DateTime.now;

  static Future<Database> _abrirArchivo() async => openDatabase(
        p.join(await getDatabasesPath(), fileName),
        version: version,
        onCreate: (db, _) => crearEsquema(db),
      );

  /// Público para armar la base en tests.
  static Future<void> crearEsquema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE $tBorrador (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        dueno TEXT NOT NULL,
        inicio TEXT NOT NULL,
        origen_id INTEGER, origen_nombre TEXT, origen_almacen_id INTEGER, origen_almacen TEXT,
        destino_id INTEGER, destino_nombre TEXT, destino_almacen_id INTEGER, destino_almacen TEXT
      )''');
    await db.execute('''
      CREATE TABLE $tItems (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL,
        producto TEXT NOT NULL,
        referencia TEXT, codigo_barras TEXT,
        lote_id INTEGER NOT NULL DEFAULT 0, lote TEXT, vence TEXT,
        cantidad REAL NOT NULL,
        unidad TEXT,
        id_propietario INTEGER NOT NULL DEFAULT 0,
        segundos INTEGER NOT NULL DEFAULT 0
      )''');
  }

  Future<Database> get _base => _db ??= _abrir();

  /// Borrador de [dueno] (usuario@empresa). Si es de otro, se descarta.
  Future<Borrador> leer(String dueno) async {
    final db = await _base;
    final filas = await db.query(tBorrador, where: 'id = 1');
    if (filas.isEmpty) return Borrador(inicio: _ahora());
    final f = filas.first;
    if (f['dueno'] != dueno) {
      await descartar();
      return Borrador(inicio: _ahora());
    }
    UbicacionBorrador? ubic(String pre) => f['${pre}_id'] == null
        ? null
        : UbicacionBorrador(
            id: f['${pre}_id'] as int,
            nombre: '${f['${pre}_nombre']}',
            almacenId: (f['${pre}_almacen_id'] as int?) ?? 0,
            almacen: f['${pre}_almacen'] as String?,
          );
    final items = await db.query(tItems, orderBy: 'id');
    return Borrador(
      origen: ubic('origen'),
      destino: ubic('destino'),
      inicio: DateTime.tryParse('${f['inicio']}') ?? _ahora(),
      items: items.map(ItemBorrador.deFila).toList(),
    );
  }

  Future<void> _asegurar(Database db, String dueno) async {
    await db.insert(
      tBorrador,
      {'id': 1, 'dueno': dueno, 'inicio': _ahora().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// [tipo]: `origen` o `destino`.
  Future<void> fijarUbicacion(String dueno, String tipo, UbicacionBorrador u) async {
    assert(tipo == 'origen' || tipo == 'destino');
    final db = await _base;
    await _asegurar(db, dueno);
    await db.update(
      tBorrador,
      {
        '${tipo}_id': u.id,
        '${tipo}_nombre': u.nombre,
        '${tipo}_almacen_id': u.almacenId,
        '${tipo}_almacen': u.almacen,
      },
      where: 'id = 1',
    );
  }

  Future<void> agregar(String dueno, ItemBorrador item) async {
    final db = await _base;
    await _asegurar(db, dueno);
    await db.insert(tItems, item.aFila()..remove('id'));
  }

  /// Suma [cantidad] a un item ya agregado (mismo producto y lote).
  Future<void> sumar(int itemId, double cantidad) async {
    final db = await _base;
    await db.rawUpdate('UPDATE $tItems SET cantidad = cantidad + ? WHERE id = ?', [cantidad, itemId]);
  }

  /// Agrega varios items en una sola transacción.
  Future<void> agregarVarios(String dueno, List<ItemBorrador> items, {bool reemplazar = false}) async {
    final db = await _base;
    await _asegurar(db, dueno);
    await db.transaction((txn) async {
      if (reemplazar) await txn.delete(tItems);
      for (final i in items) {
        await txn.insert(tItems, i.aFila()..remove('id'));
      }
    });
  }

  /// true si existía.
  Future<bool> quitar(int itemId) async {
    final db = await _base;
    return await db.delete(tItems, where: 'id = ?', whereArgs: [itemId]) > 0;
  }

  Future<void> descartar() async {
    final db = await _base;
    await db.transaction((txn) async {
      await txn.delete(tItems);
      await txn.delete(tBorrador);
    });
  }
}
