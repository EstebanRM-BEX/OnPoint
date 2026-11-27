# Plan: crashes de versiones viejas que pueden aparecer en 1.7.10

> Fecha: 2026-11-27 · Rama base: `desarrollo`
> Fuente: Crashlytics `onpoint-c71de` (Android), fallas abiertas de los últimos 7 y 30 días.
> Contexto: 1.7.10 tiene el 47 % de los usuarios activos y sus fallas vienen de 1 solo usuario. Que un error no aparezca en 1.7.10 no prueba que esté corregido.

---

## 0. Estado actual (revisado contra el código)

| # | Problema (Crashlytics) | Versiones | ¿Sigue en el código? | Fase |
|---|---|---|---|---|
| A | `SocketException` timeout 3 s (`_CustomZone.bindCallback`) | 1.7.10 | **Sí.** `core/network/reachability_probe.dart` | 1 |
| B | Null check en `pick_details_expandable_card_widget.dart:135` | 1.7.10 | Corregido en `8c7a68fa` (hoy), **no publicado** | 1 |
| C | Null check en `transferencia_multiusuario_location_dest_screen.dart:377` | 1.7.7 – 1.7.9 | **Sí**, la línea es idéntica | 1 |
| D | Provider no encontrado en `_handleClaimTap` (`transferencia_multiusuario_detail_tab_por_hacer.dart:111`) | 1.7.9 | **Sí**, sin cambios desde el 9 de octubre | 1 |
| E | `RangeError` en `list_batchs_history_screen.dart` | 1.7.7 | **Sí**, el archivo no cambia desde mayo | 1 |
| F | `Bad state: No element` en `enterprise_page.dart:107` | 1.7.1 – 1.7.7 | Probable: el archivo no se toca desde el 21 de septiembre | 2 |
| G | Null check en `AnimationController.stop` (framework) | 1.7.1 – 1.7.9 | Sin confirmar, falta ver el stack | 2 |
| H | `Bloc.add` after close (`PostLoginCoordinator._runPreloads`) | 1.7.1 – 1.7.7 | Corregido en `3b056425` (`SafeBlocMixin` en `WMSPickingBloc`). Quedan 13 blocs sin el mixin, más los 6 de transferencia multiusuario | 3 |
| — | `product_search_widget` "No element", `list_products_screen` legacy, `Provider<InfoRapidaScanBloc>`, `_handleBatchSelection` | ≤ 1.7.10 | Corregidos o código eliminado | Solo seguimiento |

> Corrección al análisis anterior: H **no** sigue abierto en 1.7.10. Lo arregló `3b056425` (22 de octubre).

---

## Fase 0: versionado confiable (requisito de todo lo demás)

**Problema:** se distribuyeron varios APK distintos como `1.7.10+21`. Hubo eventos del 7 de noviembre con un bug ya corregido el 28 de octubre. Así no se puede saber qué fixes trae cada PDA ni confirmar en Crashlytics que un fix funcionó.

1. Subir el build number (`+N`) en **cada** APK que salga de la máquina, aunque el nombre de versión sea el mismo.
2. Commitear el bump de `pubspec.yaml` en el mismo commit desde el que se compila. Compilar desde un worktree limpio, nunca desde la copia sucia (ver `feedback_commits_copia_sucia`).
3. Clave de Crashlytics `git_sha` con `--dart-define=GIT_SHA=$(git rev-parse --short HEAD)` y `FirebaseCrashlytics.instance.setCustomKey('git_sha', ...)` en `main.dart`.
4. Tag `v1.7.11+22` en el commit publicado.

**Commit:** `chore(release): build number por APK y git_sha en Crashlytics`

---

## Fase 1: hotfixes confirmados (van en 1.7.11)

### 1.1 (A) Future huérfano en `HttpReachabilityProbe`
**Causa:** `_client.headUrl(uri).timeout(_timeout)` usa el mismo valor de 3 s que `connectionTimeout`. Cuando vence `Future.timeout`, el future original sigue vivo y falla después con `SocketException`. Nadie lo escucha, así que el error llega a la zona y se registra como **fatal**.

**Fix:**
- Quitar el `.timeout()` de `headUrl/getUrl`: `connectionTimeout` ya corta la conexión.
- Para `request.close()`, usar `.timeout(_timeout, onTimeout: () { request.abort(); throw TimeoutException(...); })` en lugar de dejar la respuesta colgada.
- En `_anySuccess`, agregar `onError` al `then` para que un future que falle no quede sin capturar.

**Test:** un `HttpClient` fake que tarde más de 3 s y después falle. Se espera `false` y ningún error sin capturar (`runZonedGuarded` en el test).

**Commit:** `fix(network): evitar SocketException sin capturar en el probe de alcance`

### 1.2 (B) Card del pick
- Ya está en `8c7a68fa`. Revisar la **pantalla gemela** en `lib/features/picking/` (ver `project_picking_twin_screens`) y aplicar el mismo patrón (`?.isNotEmpty ?? false`) si se repite.

### 1.3 (C) `_selectedIndex!` en ubicación destino (transferencia multiusuario)
**Causa:** el botón se muestra con `_selectedIndex != null`, pero el `onPressed` vuelve a leer `_selectedIndex!` al presionar. Si llega una nueva página de resultados (`version != _versionVista`), el índice se pone en `null` antes del rebuild y un toque en ese intervalo hace caer la app.

**Fix:**
```dart
onPressed: () {
  final idx = _selectedIndex;
  if (idx == null) return;
  final state = context.read<TransferenciaMultiusuarioLocationDestBloc>().state;
  if (state is! TransferenciaMultiusuarioLocationDestLoaded) return;
  if (idx >= state.ubicaciones.length) return;
  _returnToScan(ubicacion: state.ubicaciones[idx]);
},
```

**Commit:** `fix(transferencia_multiusuario): no leer _selectedIndex! al confirmar ubicación`

### 1.4 (D) `context.read` después de cerrar el diálogo en `_handleClaimTap`
**Causa:** `onAccepted` usa el `context` del tab, que puede estar desmontado (la lista del pool se reconstruye por WebSocket). El `Element.widget` es null y aparece "Provider not found".

**Fix:**
```dart
void _handleClaimTap(BuildContext context, TransferenciaPoolItem item) {
  ...
  final scanBloc = context.read<TransferenciaMultiusuarioScanBloc>(); // antes del diálogo
  showDialog(
    context: context,
    builder: (dialogContext) => DialogConfirmarTomarProductoWidget(
      ...
      onAccepted: () {
        Navigator.pop(dialogContext);
        scanBloc.add(ClaimProductEvent(sessionId: sessionId, productId: productId));
      },
    ),
  );
}
```
- Agregar `SafeBlocMixin` a `TransferenciaMultiusuarioScanBloc`, para que si ya cerró se descarte el evento en lugar de tirar la app.
- Buscar el mismo patrón en todo el feature: `grep -n "onAccepted\|onConfirm" -A3 | grep "context.read"`.

**Commit:** `fix(transferencia_multiusuario): capturar el bloc antes de abrir el diálogo de reclamar`

### 1.5 (E) `RangeError` en el historial de batchs
**Causa:** `itemCount` e `itemBuilder` leen `context.read<WMSPickingBloc>().filtersHistoryBatchs` (lista mutable, sin `watch`). Si el filtro de búsqueda o el escaneo vacían la lista entre el layout y el build de un item, `[index]` queda fuera de rango.

**Fix:** tomar una copia de la lista una sola vez por build, dentro del `BlocBuilder`:
```dart
final batches = List.of(context.read<WMSPickingBloc>().filtersHistoryBatchs);
...
itemCount: batches.length,
itemBuilder: (context, index) => ... batches[index] ...
```
Como red adicional, `if (index >= batches.length) return const SizedBox.shrink();`.

**Commit:** `fix(picking): lista inmutable por build en historial de batchs`

---

## Fase 2: riesgos probables (primero diagnosticar, después corregir)

### 2.1 (F) `No element` en `enterprise_page.dart:107`
La línea 107 es `Navigator.pushReplacementNamed(context, 'auth')` dentro del listener del estado `databaseSelected`. "No element" sale del `lastWhere` interno del Navigator cuando la ruta actual ya no está presente: el listener corre dos veces o corre cuando la página ya se está reemplazando.

1. Abrir el issue en Crashlytics y ver el stack completo y las rutas de navegación para confirmarlo.
2. Fix (bajo riesgo, se puede aplicar igual):
   ```dart
   case EnterpriseStatus.databaseSelected:
     if (_navegando || !(ModalRoute.of(context)?.isCurrent ?? false)) break;
     _navegando = true;
     getIt<IStorageService>().nameDatabase = state.selectedDatabase!;
     Navigator.pushReplacementNamed(context, 'auth');
   ```
3. Agregar `listenWhen: (a, b) => a.status != b.status` al listener si no lo tiene.

**Commit:** `fix(enterprise): navegar a auth una sola vez`

### 2.2 (G) `AnimationController.stop` null check
El stack no tiene frames de la app. Hay solo 3 `AnimationController` propios (`scan_hero_card`, `audio_recorder_sheet`, `slide_to_print_button`), pero `Get.snackbar` aparece **308 veces**. GetX tiene un bug conocido: cerrar o animar un snackbar cuando su overlay ya se destruyó (navegación justo después de mostrarlo) produce exactamente este error.

1. En Crashlytics, revisar las **rutas de navegación y los logs** de los 2 eventos: qué pantalla estaba activa y si hubo un snackbar justo antes.
2. Si se confirma GetX: crear un helper `AppSnack.show(...)` en `lib/shared/` que llame a `Get.closeCurrentSnackbar()` antes de mostrar uno nuevo y que no se dispare si `Get.context == null`. Migrar los usos de forma gradual, empezando por los que van seguidos de `Navigator.pop/push`.
3. Si es uno de los 3 controllers propios: revisar `dispose()` y no llamar `stop()/forward()` sin `mounted`.

---

## Fase 3: prevención

| # | Acción | Commit |
|---|---|---|
| 3.1 | `SafeBlocMixin` en los blocs que faltan: 4 de expedition, 4 de picking_cluster, 3 de packing_pedido, `RecepcionBatchBloc` y los 6 de transferencia_multiusuario | `chore(blocs): SafeBlocMixin en los blocs restantes` |
| 3.2 | Clasificar los errores de red en la zona global (`main.dart:185`): `SocketException`, `TimeoutException`, `HandshakeException` y `HttpException` como `fatal: false`. Siguen registrados pero no cuentan como bloqueo, porque no cierran la app | `chore(crashlytics): errores de red no fatales en la zona global` |
| 3.3 | Auditoría de `context.read` dentro de callbacks de diálogos y después de un `await`: capturar el bloc antes, o revisar `mounted` | `fix: capturar blocs antes de diálogos` |
| 3.4 | Regla en `lib/features/FEATURE_TEMPLATE.md`: blocs con `SafeBlocMixin`, sin `!` sobre estado mutable dentro de `onPressed`, y listas de `ListView.builder` tomadas una sola vez por build | `docs: reglas anti-crash en FEATURE_TEMPLATE` |

---

## Pruebas en PDA (Zebra MC3300x y Urovo DT50)

| # | Caso | Esperado |
|---|---|---|
| 1 | Sin red y con servidor caído (modo avión y Wi-Fi sin salida) durante 5 min con la app abierta | Sin cierre; el banner de conexión cambia de estado |
| 2 | Transferencia multiusuario: seleccionar una ubicación y presionar Confirmar mientras se busca o pagina | Sin cierre |
| 3 | Reclamar un producto mientras otro operario reclama otro (llega un refresh del pool por WS) | Sin cierre; se reclama o queda ignorado |
| 4 | Historial de batchs: escribir y borrar rápido en el buscador y escanear mientras se hace scroll | Sin cierre |
| 5 | Empresa: seleccionar una base de datos con doble toque rápido | Navega una sola vez a login |
| 6 | Pick: abrir una card con origins sin secuencia ni placa WMS | Sin cierre |

---

## Orden y criterio de cierre

1. **Fase 0 + Fase 1** → build `1.7.11+22` desde un worktree limpio. Es lo único que bloquea la publicación.
2. **Fase 2** después del diagnóstico en Crashlytics (2.1 puede entrar en 1.7.11 porque es de bajo riesgo).
3. **Fase 3** en el siguiente ciclo.

**Cierre:** 7 días con 1.7.11 por encima del 80 % de los usuarios activos sin eventos nuevos de A, C, D, E y F. Recién ahí se cierran los issues en Crashlytics (si reaparecen, se reabren solos como regresión).

---

## Estado (2026-11-27)

| Fase | Estado | Commits |
|---|---|---|
| 0 | Hecha | `1ebd1bcb` |
| 1 | Hecha | `ced7020b`, `a8f89d20`, `d9193d8b`, `2904793d` (1.2 ya estaba en `8c7a68fa`) |
| 2 | Hecha | `cde845ff` (F), `58bc2c8e` (G) |
| 3 | Hecha en la rama `chore/prevencion-crashes` (encima de `fix/crashes-1.7.10`, **fuera** de 1.7.11) | `06764e2c` (3.1), `7186be23` (3.2), `1dca45bc` (3.3), `3fd3db9b` (3.4) |

**Diagnóstico real de la fase 2** (stacks en Crashlytics):
- **F:** `Iterable.lastWhere ← NavigatorState._pushReplacementEntry`. En el sheet de bases de datos, un segundo deslizamiento mientras el sheet se cerraba hacía otro `pop()`, que sacaba la página de empresa y la dejaba sin ruta presente. Se protegió el sheet (`isCurrent`) y la página (flag + `isActive`). Hay un test de widget que reproduce el doble envío.
- **G:** `AnimationController.reset ← Timer` de GetX `SnackbarController._removeEntry` (`Timer(200ms, _controller.reset)` después de un swipe). Tiene 12 eventos y 11 usuarios; la clave `screen` sale en todas las pantallas, con Info Rápida en el 50 %. Se agregó `isDismissible: false` a las 176 llamadas y el test `test/architecture/snackbar_no_deslizable_test.dart`.

**Fase 3, detalle:**
- 3.1: `SafeBlocMixin` en 18 blocs (expedition 4, picking_cluster 4, packing_pedido 3, recepcion_multiusuario 6 y `RecepcionBatchBloc`), más el test `test/architecture/blocs_con_safe_bloc_mixin_test.dart`.
- 3.2: los errores de red que llegan a la zona global (`isNetworkError`) se registran como no fatales.
- 3.3: 7 diálogos con el mismo patrón del crash de reclamar: expedition (asignar, validar, validar múltiple), recepción multiusuario (reclamar, liberar; feature gemela de transferencias), picking cluster (liberar zonas) y packing consolidado (desempacar después de un `await`). Los legacy de transferencias y wms_packing leen desde el context del propio diálogo con blocs globales: no tienen riesgo.
- 3.4: tabla de reglas anti-crash en `lib/features/FEATURE_TEMPLATE.md`.
