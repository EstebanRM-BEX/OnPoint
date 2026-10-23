import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:wms_app/features/queue/queue.dart';
import 'package:wms_app/src/api/api_request_service.dart';
import 'data/services/expedition_queue_handler.dart';

void setupExpeditionQueueHandlers() {
  try {
    final handler = ExpeditionQueueHandler(apiService: ApiRequestService());
    final queueService = GetIt.I<QueueSyncService>();
    queueService.registerHandler('expedition.scan', handler.handle);
    queueService.registerHandler('expedition.validate', handler.handle);
    debugPrint('✅ Handlers de expedición registrados en la cola');
  } catch (e) {
    debugPrint('⚠️ Error registrando handlers de expedición: $e');
  }
}
