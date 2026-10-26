import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:injectable/injectable.dart';
import 'package:wms_app/core/network/network_info.dart';
import '../../domain/entities/queue_item_entity.dart';
import '../../domain/repositories/queue_repository_inter.dart';

typedef QueueHandler = Future<void> Function(
  String operation,
  Map<String, dynamic> payload,
);

@lazySingleton
class QueueSyncService {
  final QueueRepositoryInter _repository;
  final NetworkInfo _networkInfo;
  final Map<String, QueueHandler> _handlers = {};

  static const Duration _defaultRetryInterval = Duration(seconds: 30);
  static const Duration _defaultPurgeDoneAfter = Duration(days: 7);

  late Duration retryInterval;
  late Duration purgeDoneAfter;

  QueueSyncService(
    this._repository,
    this._networkInfo,
  ) {
    if (_repository == null) {
      throw ArgumentError('QueueRepositoryInter cannot be null');
    }
    if (_networkInfo == null) {
      throw ArgumentError('NetworkInfo cannot be null');
    }
    retryInterval = _defaultRetryInterval;
    purgeDoneAfter = _defaultPurgeDoneAfter;
  }

  StreamSubscription<List<QueueItemEntity>>? _subscription;
  AppLifecycleListener? _lifecycle;
  Timer? _timer;

  bool get isRunning => _subscription != null;

  void registerHandler(String operation, QueueHandler handler) {
    _handlers[operation] = handler;
  }

  Future<void> start({bool observeLifecycle = true}) async {
    if (isRunning) return;

    await _repository.recoverInterruptedItems();
    await _repository.purgeOldDoneItems(purgeDoneAfter);

    _subscription = _repository.watchAll().listen((_) {});

    _timer = Timer.periodic(retryInterval, (_) => _releaseQueue());

    if (observeLifecycle) {
      _lifecycle = AppLifecycleListener(
        onResume: () => _releaseQueue(),
      );
    }
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    _timer?.cancel();
    _timer = null;
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  Future<void> releaseQueue() => _releaseQueue();

  Future<void> _releaseQueue() async {
    // Validar conexión antes de procesar
    final hasConnection = await _networkInfo.isConnected;
    if (!hasConnection) {
      debugPrint('⚠️ [Queue] Sin conexión - pausando intentos de envío');
      return;
    }

    final items = await _repository.watchAll().first;

    for (final item in items) {
      if (item.status != QueueSyncStatus.incomplete) continue;

      await _repository.updateStatus(item.id, QueueSyncStatus.processing);

      try {
        final handler = _handlers[item.operation];
        if (handler == null) {
          await _repository.updateStatus(
            item.id,
            QueueSyncStatus.error,
            error: 'Operation handler not registered: ${item.operation}',
          );
          continue;
        }

        await handler(item.operation, item.payload);
        await _repository.updateStatus(item.id, QueueSyncStatus.done);
      } catch (e) {
        await _repository.incrementAttempts(item.id);
        await _repository.updateStatus(
          item.id,
          QueueSyncStatus.incomplete,
          error: e.toString(),
        );
      }
    }
  }
}
