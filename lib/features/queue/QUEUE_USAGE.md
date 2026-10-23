# Processing Queue - Guía de Uso

## Fase 1 ✅ - Core Completado

El módulo `queue` está listo con:
- Tabla SQLite para persistencia
- RetryPolicy inteligente (ApiUnreachable, 5xx, timeout → retry)
- Auto-recovery en startup
- Auto-purge de items antiguos

## Fase 2 - Integración en Repositorios

### Ejemplo: Inventario

Cuando un repositorio necesita enqueue un envío a Odoo:

```dart
// En inventario_repository_impl.dart
import 'package:wms_app/features/queue/queue.dart';

class InventarioRepositoryImpl {
  final QueueRepositoryInter _queueRepository;
  final ApiRequestService _apiService;

  // En cualquier método que haga POST/PUT a Odoo:
  Future<void> createMove({required MoveData data}) async {
    try {
      // Intenta enviar
      final response = await _apiService.postInventario(
        endpoint: '/api/stock.move/create',
        body: data.toJson(),
      );
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return; // Éxito
      }
      
      // Si hay error temporal (5xx, 408), enqueue
      if (_isTemporaryError(response.statusCode)) {
        await _queueRepository.enqueueItem(
          operation: 'inventario.create_move',
          payload: {
            'endpoint': '/api/stock.move/create',
            'body': data.toJson(),
          },
        );
        return;
      }
      
      throw Exception('Error ${response.statusCode}');
    } on SocketException catch (_) {
      // Sin conexión → enqueue y relanzar
      await _queueRepository.enqueueItem(
        operation: 'inventario.create_move',
        payload: {
          'endpoint': '/api/stock.move/create',
          'body': data.toJson(),
        },
      );
      rethrow;
    }
  }
  
  bool _isTemporaryError(int? code) =>
      code == null || code == 408 || code == 429 || code! >= 500;
}
```

### Handler Automático

El handler `InventarioQueueHandler` reintenta automáticamente cada item con backoff:

```dart
// inventario_injection.dart
void setupInventarioQueueHandlers() {
  // Registrado en main.dart
  // Cuando la cola se libera, reintentan los items
}
```

## Cómo Funciona

1. **Enqueue**: Feature guarda item con status `incomplete` en SQLite
2. **Auto-Release**: QueueSyncService:
   - Al iniciar (startup)
   - Cuando vuelve la conexión (network change)
   - Cada minuto (retry timer)
   - Al volver de background (foreground)
3. **Reintento**: RetryPolicy decide si seguir o parar
4. **Cleanup**: Items en `done` se borran después de 7 días

## Estados del Item

- `incomplete` → en cola, pendiente de envío
- `processing` → intentando enviar ahora
- `done` → enviado exitosamente
- `error` → falló (max attempts, operación desconocida, etc)

## Próximos Pasos

- [ ] Integrar en más features (expedición, packing, devoluciones)
- [ ] Dashboard de debug (pantalla de cola pendiente)
- [ ] Métricas en Firebase Performance
- [ ] Tests unitarios

## Testing en Emulador

```bash
# 1. Crear movimiento sin conexión (airplane mode)
# 2. Ver item en SQLite: `queue_items` table
# 3. Conectar → debería enviarse automáticamente
```
