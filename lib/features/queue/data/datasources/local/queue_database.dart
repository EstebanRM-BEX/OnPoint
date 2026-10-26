import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class QueueDatabase {
  static const String fileName = 'queue.db';
  static const int version = 2;
  static const String tItems = 'queue_items';

  QueueDatabase();
  QueueDatabase.withDatabase(Database db) : _db = db;

  Database? _db;
  Future<Database>? _opening;

  Future<Database> get database async {
    final db = _db;
    if (db != null && db.isOpen) return db;
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), fileName);
    final db = await openDatabase(
      path,
      version: version,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = OFF'),
      onCreate: (db, _) => createSchema(db),
      onUpgrade: (db, oldV, newV) async {
        if (oldV < 2) {
          // Agregar nuevas columnas para patrón outbox
          // Usar IF NOT EXISTS para evitar errores si la columna ya existe
          final columns = ['title', 'subtitle', 'result', 'next_attempt_at', 'group_key', 'owner'];
          for (final col in columns) {
            try {
              await db.execute('ALTER TABLE $tItems ADD COLUMN $col TEXT');
            } catch (e) {
              // Columna ya existe o error de otro tipo: continuar
              debugPrint('⚠️ [Queue] Migración: No se pudo agregar columna $col: $e');
            }
          }

          // Crear índice para fetchDue con next_attempt_at
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_status_next_attempt ON $tItems(status, next_attempt_at)',
          );
        }
      },
    );
    _db = db;
    return db;
  }

  static Future<void> createSchema(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE $tItems (
        id TEXT PRIMARY KEY,
        operation TEXT NOT NULL,
        payload TEXT NOT NULL,
        status TEXT NOT NULL,
        priority TEXT NOT NULL,
        attempts INTEGER DEFAULT 0,
        last_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        processed_at TEXT,
        title TEXT,
        subtitle TEXT,
        result TEXT,
        next_attempt_at TEXT,
        group_key TEXT,
        owner TEXT
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_status ON $tItems(status)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_priority_created ON $tItems(priority, created_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_status_next_attempt ON $tItems(status, next_attempt_at)',
    );
  }

  Future<void> close() async => await _db?.close();
}
