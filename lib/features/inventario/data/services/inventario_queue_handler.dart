import 'package:flutter/material.dart';
import 'package:wms_app/src/api/api_request_service.dart';

class InventarioQueueHandler {
  final ApiRequestService _apiService;

  InventarioQueueHandler({required ApiRequestService apiService})
      : _apiService = apiService;

  Future<void> handle(
    String operation,
    Map<String, dynamic> payload,
  ) async {
    debugPrint('🔄 InventarioQueueHandler: procesando $operation');

    if (operation == 'inventario.create_move') {
      await _handleCreateMove(operation, payload);
    } else {
      throw Exception('Operación desconocida: $operation');
    }
  }

  Future<void> _handleCreateMove(
    String operation,
    Map<String, dynamic> payload,
  ) async {
    final endpoint = payload['endpoint'] as String?;
    final body = payload['body'] as Map<String, dynamic>?;

    if (endpoint == null || body == null) {
      throw Exception('Payload inválido para inventario.create_move');
    }

    final response = await _apiService.postInventario(
      endpoint: endpoint,
      isLoadinDialog: false,
      isunecodePath: payload['isunecodePath'] as bool? ?? false,
      body: body,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Error ${response.statusCode}: ${response.body}',
      );
    }

    debugPrint('✅ InventarioQueueHandler: $operation completado');
  }
}
