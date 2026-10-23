import 'package:flutter/material.dart';
import 'package:wms_app/src/api/api_request_service.dart';

class ExpeditionQueueHandler {
  final ApiRequestService _apiService;

  ExpeditionQueueHandler({required ApiRequestService apiService})
      : _apiService = apiService;

  Future<void> handle(
    String operation,
    Map<String, dynamic> payload,
  ) async {
    debugPrint('🔄 ExpeditionQueueHandler: procesando $operation');

    if (operation == 'expedition.scan' || operation == 'expedition.validate') {
      await _handleExpeditionOperation(operation, payload);
    } else {
      throw Exception('Operación desconocida: $operation');
    }
  }

  Future<void> _handleExpeditionOperation(
    String operation,
    Map<String, dynamic> payload,
  ) async {
    final endpoint = payload['endpoint'] as String?;
    final body = payload['body'] as Map<String, dynamic>?;

    if (endpoint == null || body == null) {
      throw Exception('Payload inválido para $operation');
    }

    final response = await _apiService.postPacking(
      endpoint: endpoint,
      isLoadinDialog: false,
      body: body,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Error ${response.statusCode}: ${response.body}',
      );
    }

    debugPrint('✅ ExpeditionQueueHandler: $operation completado');
  }
}
