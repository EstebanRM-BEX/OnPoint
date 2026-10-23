# Plan de Mejoras: Patrón Outbox para Cola de Procesamiento

## Basado en: Omnia App (Flutter)

### Estado Actual ✅
- ✅ SQLite persistence (queue.db)
- ✅ Básico de estados: incomplete, processing, done, error
- ✅ Reintentos periódicos (1 min)
- ✅ QueueSyncService con handlers registrados
- ✅ Validación de conexión antes de envío
- ✅ UI moderna con JSON formatting

### Mejoras Fase 1 (Próximas)

#### 1. Estado "review" para casos ambiguos
**Propósito**: Evitar duplicados cuando no se sabe si una petición llegó (timeout, 502/504)

```
Antes: error → usuario intenta reintentar → duplicado posible
Ahora: review → usuario verifica si llegó → "Ya llegó" o "Reenviar"
```

**Cambio**:
- [x] Agregar enum review a QueueSyncStatus
- [ ] En ApiRequestService: clasificar errores
- [ ] En QueueSyncService: error timeout → review (no error)
- [ ] UI: mostrar "Revisar" con acciones "Ya llegó" / "Reenviar"

#### 2. Política de reintentos clasificada
**Propósito**: Decisiones inteligentes según el tipo de error

| Error | Clasificación | Decisión |
|-------|---|---|
| Sin red (DNS, offline) | NotReached | WaitForConnection: sin gastar intento |
| Sesión vencida (401) | SessionExpired | WaitForLogin: sin gastar intento |
| Timeout, 502/504 | MaybeDelivered | MarkReview: usuario decide |
| 4xx, rechazo negocio | Rejected | MarkError: eliminar |
| 500/503 | Retryable | RetryLater con espera creciente |
| Payload inválido | Unsendable | MarkError: eliminar |

**Implementar**:
- [ ] Crear `retry_policy.dart` mejorado con clasificación
- [ ] En handlers: lanzar excepciones tipadas
- [ ] En QueueSyncService: aplicar política según error

#### 3. Espera creciente entre reintentos
**Propósito**: No saturar servidor en errores persistentes

```
Intento 1: inmediato
Intento 2: 30 s
Intento 3: 2 min
Intento 4: 10 min
Intento 5: MarkError (máximo alcanzado)
```

**Campo agregado**: `nextAttemptAt: DateTime?`

**Cambio**:
- [ ] Calcular nextAttemptAt con espera creciente
- [ ] En fetchDue: solo traer items cuyo nextAttemptAt pasó

#### 4. Recuperación de colgados
**Propósito**: Si se cierra la app durante "processing", evitar que quede indefinidamente

**Lógica**:
```
Al arrancar:
  Si processing AND updated_at > 2 min → review (nunca vuelve a pending)
```

**Implementar**:
- [ ] En QueueSyncService.start(): recoverHangedItems()
- [ ] Transición automática processing → review

#### 5. Campo owner para multi-usuario
**Propósito**: En PDAs compartidas, usuario A no envía items de usuario B

```
Al cambiar de usuario:
  - items con owner != currentUser: no enviar
  - Al desloguear: avisar si hay items sin enviar
```

**Campo agregado**: `owner: String?`

**Cambio**:
- [ ] En enqueueItem: guardar owner = currentUser
- [ ] En _releaseQueue: filtrar por owner
- [ ] UI: avisar antes de desloguear

### Mejoras Fase 2 (Después)

#### 6. Group key para operaciones ordenadas
**Propósito**: Si el usuario hace [crear pedido] → [crear envío], no enviar envío antes que pedido

**Campo agregado**: `groupKey: String?`

**Cambio**:
- [ ] En fetchDue: solo traer primer ítem del grupo
- [ ] En enqueueItem: permitir especificar groupKey

#### 7. Title/subtitle para mejor UX
**Propósito**: Mostrar "Pedido #123" en lugar de "order.create"

**Campos agregados**: `title: String?`, `subtitle: String?`

**Cambio**:
- [ ] En handlers: calcular title/subtitle
- [ ] UI: mostrar en lugar de operation name

#### 8. Result para guardar respuesta del servidor
**Propósito**: Mostrar "Pedido creado con ID S00347"

**Campo agregado**: `result: String?`

**Cambio**:
- [ ] En handlers: guardar resultado importante
- [ ] UI: mostrar resultado en done

### Mejoras Fase 3 (Futuro)

#### 9. Segundo plano con workmanager
**Propósito**: Enviar aunque la app esté cerrada

```
- Tarea periódica cada 15 min si hay red
- Tarea única "apenas haya red" si hay pendientes
```

#### 10. Idempotencia con Idempotency-Key
**Propósito**: Servidor ignora duplicados automáticamente

```
POST /api/quant_post
Idempotency-Key: {queue_item.id}
```

#### 11. Transacciones atómicas
**Propósito**: Datos locales + enqueue en una transacción (todo o nada)

```
uow.run(() async {
  await inventory.createMove(...); // datos locales
  await queue.enqueue(...);        // agregar a cola
  // Si falla cualquiera: ambas se revierten
});
```

### Referencias

**Archivos de Omnia a estudiar**:
- `lib/core/queue/` → QueueHandler interface
- `lib/features/queue/domain/policies/retry_policy.dart`
- `lib/features/queue/data/repositories/queue_repository_impl.dart` → release()
- `lib/features/queue/data/datasources/queue_local_datasource.dart` → fetchDue, claim
- `lib/features/orders/data/queue/order_create_queue_handler.dart` → ejemplo handler

### Checklist de Implementación

**Fase 1**:
- [ ] Estado review + UI
- [ ] Clasificación de errores
- [ ] Espera creciente
- [ ] Recuperación de colgados
- [ ] Owner para multi-usuario

**Fase 2**:
- [ ] Group key
- [ ] Title/subtitle
- [ ] Result

**Fase 3**:
- [ ] Workmanager
- [ ] Idempotency-Key
- [ ] Transacciones atómicas

### Notas

1. **Compatibilidad**: Los nuevos campos son opcionales, no rompen lo existente
2. **Gradual**: No hay que implementar todo de una, se puede por fases
3. **Testing**: Usar SQLite en memoria + reloj falso para tests
4. **SQL**: Necesita index en `(status, next_attempt_at)` para fetchDue eficiente
