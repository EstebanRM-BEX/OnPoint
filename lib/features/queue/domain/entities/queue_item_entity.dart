import 'package:equatable/equatable.dart';

/// Estados de la cola siguiendo el patrón outbox
/// - incomplete: espera turno (o su reintento)
/// - processing: se está enviando ahora
/// - done: aceptado por el servidor
/// - error: rechazado (dato inválido, regla negocio)
/// - review: ambiguo (timeout, 502/504 - no se sabe si llegó)
enum QueueSyncStatus { incomplete, processing, done, error, review }

enum QueuePriority { low, normal, high }

class QueueItemEntity extends Equatable {
  const QueueItemEntity({
    required this.id,
    required this.operation,
    required this.payload,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.priority = QueuePriority.normal,
    this.attempts = 0,
    this.lastError,
    this.processedAt,
    this.title,
    this.subtitle,
    this.result,
    this.nextAttemptAt,
    this.groupKey,
    this.owner,
  });

  final String id;
  final String operation;
  final Map<String, dynamic> payload;
  final QueueSyncStatus status;
  final QueuePriority priority;
  final int attempts;
  final String? lastError;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? processedAt;

  /// Título para mostrar al usuario (ej: "Inventario Rápido")
  final String? title;

  /// Subtítulo (ej: cantidad de items)
  final String? subtitle;

  /// Respuesta del servidor tras enviarse
  final String? result;

  /// Cuándo intentar de nuevo (para espera creciente)
  final DateTime? nextAttemptAt;

  /// Agrupa operaciones que deben salir en orden
  final String? groupKey;

  /// De qué usuario es (para multi-usuario)
  final String? owner;

  @override
  List<Object?> get props => [
    id,
    operation,
    payload,
    status,
    priority,
    attempts,
    lastError,
    createdAt,
    updatedAt,
    processedAt,
    title,
    subtitle,
    result,
    nextAttemptAt,
    groupKey,
    owner,
  ];

  QueueItemEntity copyWith({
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
    return QueueItemEntity(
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
