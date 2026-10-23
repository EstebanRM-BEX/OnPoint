import 'dart:io';
import 'package:flutter/material.dart';
import 'package:wms_app/features/queue/queue.dart';
import 'package:wms_app/src/api/api_request_service.dart';

extension ApiQueueExtension on ApiRequestService {
  /// Intenta enviar a Odoo; si falla por red, enqueue automáticamente.
  Future<void> postInventarioWithQueue({
    required String operation,
    required String endpoint,
    required bool isLoadinDialog,
    required bool isunecodePath,
    required Map<String, dynamic>? body,
    required QueueRepositoryInter queueRepository,
  }) async {
    try {
      final response = await postInventario(
        endpoint: endpoint,
        isLoadinDialog: isLoadinDialog,
        isunecodePath: isunecodePath,
        body: body,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        debugPrint('✅ [$operation] Enviado exitosamente');
        return;
      }

      if (response.statusCode >= 500 || response.statusCode == 408) {
        debugPrint('⚠️ [$operation] Error temporal (${response.statusCode}), enqueue');
        await queueRepository.enqueueItem(
          operation: operation,
          payload: {
            'endpoint': endpoint,
            'body': body,
            'isunecodePath': isunecodePath,
          },
          priority: QueuePriority.normal,
        );
        return;
      }

      throw Exception('HTTP ${response.statusCode}: ${response.body}');
    } on SocketException catch (e) {
      debugPrint('🔌 [$operation] Sin conexión, enqueue: $e');
      await queueRepository.enqueueItem(
        operation: operation,
        payload: {
          'endpoint': endpoint,
          'body': body,
          'isunecodePath': isunecodePath,
        },
        priority: QueuePriority.normal,
      );
      rethrow;
    }
  }
}
