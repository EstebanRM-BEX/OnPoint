import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:wms_app/features/queue/queue.dart';
import 'package:wms_app/src/api/api_request_service.dart';
import 'data/services/inventario_queue_handler.dart';

void setupInventarioQueueHandlers() {
  final getIt = GetIt.instance;

  final handler = InventarioQueueHandler(
    apiService: ApiRequestService(),
  );

  final queueService = getIt<QueueSyncService>();
  queueService.registerHandler(
    'inventario.create_move',
    (operation, payload) => handler.handle(operation, payload),
  );

  debugPrint('✅ Inventario queue handlers registrados');
}
