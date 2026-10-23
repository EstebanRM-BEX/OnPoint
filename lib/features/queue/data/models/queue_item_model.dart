import 'dart:convert';
import '../../domain/entities/queue_item_entity.dart';

class QueueItemModel extends QueueItemEntity {
  const QueueItemModel({
    required super.id,
    required super.operation,
    required super.payload,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
    super.priority = QueuePriority.normal,
    super.attempts = 0,
    super.lastError,
    super.processedAt,
    super.title,
    super.subtitle,
    super.result,
    super.nextAttemptAt,
    super.groupKey,
    super.owner,
  });

  factory QueueItemModel.fromJson(Map<String, dynamic> json) {
    return QueueItemModel(
      id: json['id'] as String,
      operation: json['operation'] as String,
      payload: json['payload'] is String
          ? jsonDecode(json['payload'] as String) as Map<String, dynamic>
          : json['payload'] as Map<String, dynamic>,
      status: QueueSyncStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => QueueSyncStatus.incomplete,
      ),
      priority: QueuePriority.values.firstWhere(
        (e) => e.name == json['priority'],
        orElse: () => QueuePriority.normal,
      ),
      attempts: json['attempts'] as int? ?? 0,
      lastError: json['last_error'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      processedAt: json['processed_at'] is String
          ? DateTime.parse(json['processed_at'] as String)
          : null,
      title: json['title'] as String?,
      subtitle: json['subtitle'] as String?,
      result: json['result'] as String?,
      nextAttemptAt: json['next_attempt_at'] is String
          ? DateTime.parse(json['next_attempt_at'] as String)
          : null,
      groupKey: json['group_key'] as String?,
      owner: json['owner'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'operation': operation,
    'payload': jsonEncode(payload),
    'status': status.name,
    'priority': priority.name,
    'attempts': attempts,
    'last_error': lastError,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'processed_at': processedAt?.toIso8601String(),
    'title': title,
    'subtitle': subtitle,
    'result': result,
    'next_attempt_at': nextAttemptAt?.toIso8601String(),
    'group_key': groupKey,
    'owner': owner,
  };

  @override
  QueueItemModel copyWith({
    String? id,
    String? operation,
    Map<String, dynamic>? payload,
    QueueSyncStatus? status,
    QueuePriority? priority,
    int? attempts,
    String? lastError,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? processedAt,
    String? title,
    String? subtitle,
    String? result,
    DateTime? nextAttemptAt,
    String? groupKey,
    String? owner,
  }) {
    return QueueItemModel(
      id: id ?? this.id,
      operation: operation ?? this.operation,
      payload: payload ?? this.payload,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      attempts: attempts ?? this.attempts,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      processedAt: processedAt ?? this.processedAt,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      result: result ?? this.result,
      nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
      groupKey: groupKey ?? this.groupKey,
      owner: owner ?? this.owner,
    );
  }
}
