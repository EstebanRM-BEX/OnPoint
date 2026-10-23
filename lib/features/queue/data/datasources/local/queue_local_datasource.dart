import 'package:sqflite/sqflite.dart';
import '../../../domain/entities/queue_item_entity.dart';
import '../../models/queue_item_model.dart';
import 'queue_database.dart';

abstract interface class QueueLocalDataSourceInter {
  Stream<List<QueueItemEntity>> watchAll();
  Future<List<QueueItemEntity>> getAll();
  Future<void> insert(QueueItemModel item);
  Future<void> update(QueueItemModel item);
  Future<void> delete(String id);
  Future<QueueItemEntity?> getById(String id);
}

class QueueLocalDataSourceImpl implements QueueLocalDataSourceInter {
  final QueueDatabase _db;

  QueueLocalDataSourceImpl(this._db);

  @override
  Stream<List<QueueItemEntity>> watchAll() async* {
    final database = await _db.database;
    // Simple polling stream every 500ms
    while (true) {
      try {
        final result = await database.query(
          QueueDatabase.tItems,
          orderBy: 'priority DESC, created_at ASC',
        );
        yield result.map((e) => QueueItemModel.fromJson(e)).toList();
      } catch (e) {
        yield [];
      }
      await Future.delayed(const Duration(milliseconds: 500));
    }
  }

  @override
  Future<List<QueueItemEntity>> getAll() async {
    final database = await _db.database;
    final result = await database.query(
      QueueDatabase.tItems,
      orderBy: 'priority DESC, created_at ASC',
    );
    return result.map((e) => QueueItemModel.fromJson(e)).toList();
  }

  @override
  Future<void> insert(QueueItemModel item) async {
    final database = await _db.database;
    await database.insert(
      QueueDatabase.tItems,
      item.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> update(QueueItemModel item) async {
    final database = await _db.database;
    await database.update(
      QueueDatabase.tItems,
      item.toJson(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  @override
  Future<void> delete(String id) async {
    final database = await _db.database;
    await database.delete(
      QueueDatabase.tItems,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<QueueItemEntity?> getById(String id) async {
    final database = await _db.database;
    final result = await database.query(
      QueueDatabase.tItems,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return result.isNotEmpty ? QueueItemModel.fromJson(result.first) : null;
  }
}
