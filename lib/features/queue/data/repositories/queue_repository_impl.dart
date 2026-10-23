import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/queue_item_entity.dart';
import '../../domain/repositories/queue_repository_inter.dart';
import '../datasources/local/queue_local_datasource.dart';
import '../models/queue_item_model.dart';

class QueueRepositoryImpl implements QueueRepositoryInter {
  final QueueLocalDataSourceInter _localDataSource;

  QueueRepositoryImpl(this._localDataSource);

  @override
  Stream<List<QueueItemEntity>> watchAll() => _localDataSource.watchAll();

  @override
  Future<void> enqueueItem({
    required String operation,
    required Map<String, dynamic> payload,
    QueuePriority priority = QueuePriority.normal,
    String? id,
    String? title,
    String? subtitle,
  }) async {
    final now = DateTime.now();
    debugPrint('✋ [QueueRepo.enqueueItem] ENTRADA - title: $title');
    debugPrint('✋ [QueueRepo.enqueueItem] ENTRADA - subtitle: $subtitle');
    final item = QueueItemModel(
      id: id ?? const Uuid().v4(),
      operation: operation,
      payload: payload,
      status: QueueSyncStatus.incomplete,
      priority: priority,
      createdAt: now,
      updatedAt: now,
      title: title,
      subtitle: subtitle,
    );
    debugPrint('✋ [QueueRepo.enqueueItem] MODELO CREADO - item.id: ${item.id}');
    debugPrint('✋ [QueueRepo.enqueueItem] MODELO CREADO - item.title: ${item.title}');
    debugPrint('✋ [QueueRepo.enqueueItem] MODELO CREADO - item.subtitle: ${item.subtitle}');
    await _localDataSource.insert(item);
    debugPrint('✋ [QueueRepo.enqueueItem] SALIDA - Insertado en BD');
  }

  @override
  Future<void> updateStatus(
    String id,
    QueueSyncStatus status, {
    String? error,
  }) async {
    final item = await _localDataSource.getById(id);
    if (item == null) return;

    final model = QueueItemModel(
      id: item.id,
      operation: item.operation,
      payload: item.payload,
      status: status,
      priority: item.priority,
      attempts: item.attempts,
      lastError: error,
      createdAt: item.createdAt,
      updatedAt: DateTime.now(),
      processedAt: status == QueueSyncStatus.done ? DateTime.now() : item.processedAt,
    );

    await _localDataSource.update(model);
  }

  @override
  Future<void> incrementAttempts(String id) async {
    final item = await _localDataSource.getById(id);
    if (item == null) return;

    final model = QueueItemModel(
      id: item.id,
      operation: item.operation,
      payload: item.payload,
      status: item.status,
      priority: item.priority,
      attempts: item.attempts + 1,
      lastError: item.lastError,
      createdAt: item.createdAt,
      updatedAt: DateTime.now(),
      processedAt: item.processedAt,
    );

    await _localDataSource.update(model);
  }

  @override
  Future<void> purgeOldDoneItems(Duration olderThan) async {
    final items = await _localDataSource.getAll();
    final cutoff = DateTime.now().subtract(olderThan);

    for (final item in items) {
      if (item.status == QueueSyncStatus.done &&
          (item.processedAt?.isBefore(cutoff) ?? false)) {
        await _localDataSource.delete(item.id);
      }
    }
  }

  @override
  Future<void> recoverInterruptedItems() async {
    final items = await _localDataSource.getAll();
    for (final item in items) {
      if (item.status == QueueSyncStatus.processing) {
        await updateStatus(item.id, QueueSyncStatus.incomplete);
      }
    }
  }

  @override
  Future<void> deleteItem(String id) async {
    await _localDataSource.delete(id);
  }
}
