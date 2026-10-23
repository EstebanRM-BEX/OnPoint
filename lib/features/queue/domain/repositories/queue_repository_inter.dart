import '../entities/queue_item_entity.dart';

abstract interface class QueueRepositoryInter {
  Stream<List<QueueItemEntity>> watchAll();
  Future<void> enqueueItem({
    required String operation,
    required Map<String, dynamic> payload,
    QueuePriority priority = QueuePriority.normal,
    String? id,
    String? title,
    String? subtitle,
  });
  Future<void> updateStatus(String id, QueueSyncStatus status, {String? error});
  Future<void> incrementAttempts(String id);
  Future<void> purgeOldDoneItems(Duration olderThan);
  Future<void> recoverInterruptedItems();
  Future<void> deleteItem(String id);
}
