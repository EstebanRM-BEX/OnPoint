# Asistente OnPoint

Asistente conversacional de bodega dentro de la app: consulta productos, ubicaciones y stock en Odoo, edita productos, guía inventarios y arma transferencias. Usa **Claude Haiku 5.5** (`claude-haiku-5-5`) a través de un proxy propio.

> Historia: hasta el 2026-12-07 corría en Google CX Agent Studio (proyecto `cx-agent360`). CX quedó sin facturación y se migró a la API de Claude. Las instrucciones, las herramientas y la pantalla del chat se conservaron; los archivos de CX (instrucciones para la consola, OpenAPI y mocks) se retiraron.

## Arquitectura

```
App (PDA)  ──►  Proxy (Easypanel)  ──►  API de Claude
   ▲                │
   └── ejecuta las herramientas en Odoo con la sesión del usuario
```

- **Proxy:** `/Volumes/Baneste/backend/onpoint-asistente-proxy` (Node 24 + TypeScript, repo git local). Desplegado en Easypanel (proyecto `onpoint_asistente`, servicio `proxy`) → `https://onpoint-asistente-proxy.ytkcy1.easypanel.host`.
  - Guarda la clave de Anthropic (nunca va en el APK).
  - Agrega las instrucciones (`prompts/sistema.md`) y las herramientas (`src/tools.ts`) y llama a Claude.
  - Limita el gasto: USD 1/día en total, USD 0.5 por equipo y peticiones por minuto.
  - Dashboard de consumo en `/dashboard`; la clave está en `dashboard.local.txt` del proxy.
  - Guarda los votos 👍/👎 y la revisión de cada caso (ver abajo).
- **App:** `lib/features/asistente_cx/`.
  - `asistente_remote_data_source.dart`: cliente del proxy (token, `/v1/chat`).
  - `asistente_cx_repository_impl.dart`: historial y bucle de herramientas (hasta 6 vueltas por pregunta). La API no guarda nada: la app reenvía el historial, incluido el thinking, tal cual.
  - `agente_tools_executor.dart`: ejecuta las herramientas en Odoo con los mismos endpoints de la app.
  - `agente_transferencia.dart` y `local/transferencia_borrador_db.dart`: modo transferencia.
  - `resumen_productos_data_source.dart`: conteos del catálogo (`product_quants` en SQLite).
  - `voz_asistente.dart` y `AsistenteTts.kt`: dictado y lectura en voz alta (TTS nativo).

## Autenticación

1. La app manda `X-App-Key` (`ASISTENTE_APP_KEY`, va en el APK) y `X-Device-Id`.
2. `POST /v1/sesion` con `{cliente, session_id}` de Odoo. El proxy valida la sesión contra ese Odoo y entrega un token de 12 h atado al equipo (`TOKEN_SECRET`).
3. `POST /v1/chat` con `Authorization: Bearer <token>`. Si el token vence, la app pide otro sola. Si la sesión de Odoo venció, pide volver a iniciar sesión.

El usuario y el cliente del dashboard salen del token, no de lo que diga la app.

## Herramientas

| Herramienta | Qué hace |
|---|---|
| `consultar_por_codigo_barras`, `consultar_por_id` | Info rápida de producto o ubicación |
| `stock_de_producto` | Stock por ubicación y lote |
| `buscar_producto` | Búsqueda por nombre, referencia o código |
| `listar_ubicaciones` | Total, búsqueda o lista para elegir |
| `resumen_productos` | Cuántos productos hay (total, por categoría o ubicación) |
| `actualizar_producto` | Cambia nombre o código de barras (con confirmación) |
| `actualizar_ubicacion` | Cambia nombre (último tramo) o código de una ubicación. No deja repetir el nombre en la misma bodega ni el código en otra ubicación o producto; avisa reimprimir la etiqueta si tiene stock (con confirmación) |
| `ubicacion_mas_cercana` | Hasta 3 ubicaciones con disponible del producto más cercanas por nombre (R, luego N, luego P) a donde está el usuario, misma bodega (`ubicacion_cercana.dart`) |
| `consultar_documento` | Estado de un documento pendiente por consecutivo WMS, origen o tercero: líneas, procesadas, % avance, responsable, tiempos y hasta 5 pendientes (`documentos_operacion.dart`). El asistente pregunta operación y modalidad antes |
| `informe_documentos` | Informe de uno o varios documentos pendientes: avance y estado, cantidades pedidas vs hechas, tiempos y responsables, novedades. Se muestra en el chat con dona y barras (`informe_documentos.dart`, `informe_operacion_card.dart`, sin librerías de gráficas) |
| `info_dispositivo` | Versión y build de la app, modelo y fabricante del equipo, device_id (MAC o IMEI), servidor, usuario y rol. Local, sin Odoo |
| `mis_bodegas` | Bodegas asignadas al usuario (`/api/configurations`, `allowed_warehouses`) |
| `mis_permisos` | Permisos del usuario por módulo; muestra las tarjetas de la pantalla de permisos (`PermissionSection`) |
| `listar_novedades`, `listar_tipos_empaque` | Novedades de picking y empaques |
| `codigo_conteo`, `lotes_de_producto`, `registrar_conteo` | Modo inventario |
| `transferencia_estado`, `_ubicacion`, `_agregar`, `_quitar`, `_cargar_origen`, `_crear`, `_descartar` | Modo transferencia y reubicar una ubicación completa |

Toda acción que modifica Odoo muestra una tarjeta con Confirmar/Cancelar en la app; un "sí" escrito no basta.

### Consultar documentos

`documentos_operacion.dart` usa los mismos listados que las pantallas (mapa de endpoints WMS). Solo ven documentos **pendientes asignables** al usuario; los terminados no aparecen.

| Tipo | Endpoint | Rol |
|---|---|---|
| Picking por pedido / batch / componentes batch / componentes pick / cluster | `transferencias/pick`, `batchs`, `batchs/componentes`, `picking/componentes`, `cluster/picking_batchs` | picking |
| Packing por batch / pedido / consolidado | `batch_packing`, `transferencias/pack`, `batch_packing_unificado` | packing |
| Transferencia interna / multiusuario | `transferencias`, `transfer/sessions` | transfer |
| Devolución por batch / individual | `recepciones/batchs`, `recepciones/devs` | reception |
| Recepción individual / multiusuario | `recepciones`, `receipt/sessions` | reception |
| Conteo físico | `inventory/all_orders` | inventory |
| Expedición | `transferencias/out` | cualquiera |

Busca sin importar mayúsculas en nombre, origen y tercero (también dentro de los pedidos de un batch); si hay coincidencia exacta, solo esa. El avance sale de las listas de líneas pendientes y enviadas, o de `progress_percent` y `pending_tasks` en multiusuario. Las claves de cada respuesta se tomaron de los modelos de la app; falta confirmarlas con datos reales en la PDA.

### Informes

`informe_documentos` usa los mismos listados y permisos que `consultar_documento`. El asistente pregunta operación, modalidad y si es de un documento o de varios (todos los pendientes del tipo, con filtro opcional por origen o tercero).

- **Un documento:** estado, líneas procesadas/total, responsable, inicio, fin y duración, cantidades por producto (hechas/pedidas, faltantes) y novedades.
- **Varios:** además, avance por documento (el menor primero), documentos por responsable y por estado, y duración promedio.
- Multiusuario y conteo no traen líneas en el listado: su informe es de avance y tiempos, sin cantidades ni novedades. El avance por operario en multiusuario necesitaría otro endpoint.
- Las cantidades salen de `quantity_ordered`/`quantity_done` (y equivalentes) de cada línea: falta validarlas con datos reales.

### Permisos

Reglas en `permisos_herramientas.dart`, con el perfil de `/api/configurations` (las mismas de la app):

| Herramientas | Requiere |
|---|---|
| `actualizar_producto` | permiso `updateItemInventory` |
| `actualizar_ubicacion` | permiso `updateLocationInventory` (cualquier rol, como Info Rápida) |
| `registrar_conteo` | rol `inventory` |
| `transferencia_*` | rol `transfer` |
| `codigo_conteo`, `lotes_de_producto` | rol `inventory` o `transfer` |

El rol `admin` tiene acceso a todo. Las consultas no se controlan.

1. **Herramientas ocultas.** La app manda `herramientas_ocultas` en cada pregunta; el perfil se guarda 10 min. El proxy no se las pasa a Claude, así que el modelo responde que el usuario no tiene ese permiso. Si no se puede leer el perfil, no se oculta nada.
2. **Revalidar.** Antes de ejecutar cualquier herramienta controlada se revisa el permiso. Las acciones (`actualizar_producto`, `actualizar_ubicacion`, `registrar_conteo`, `transferencia_crear`) piden el perfil de nuevo a Odoo. Si no se puede verificar, no se ejecutan.

### Modo transferencia

- Un solo origen y un solo destino por transferencia.
- Cada producto se valida con `validar_stock` al agregarlo; si el mismo producto y lote se repite, se suma.
- La lista se guarda en `asistente_transferencia.db` (base propia, un borrador por equipo, del usuario@empresa que lo armó).
- Al crear se envía `transferencias/create_trasferencia` y se muestra el nombre que devuelve Odoo.
- Un timeout al crear es un resultado incierto: la lista no se borra y se pide revisar en Odoo antes de reintentar.

## Terminar recepción

- `terminar_recepcion {busqueda}`: solo recepciones individuales pendientes (`recepciones`). Permiso: rol `reception` o `admin` y `hideValidateReception` distinto de `true` (revalidado con el perfil fresco).
- `PlanTerminarRecepcion` (en `terminar_recepcion.dart`) reproduce el diálogo "Confirmar Recepcion": recibidas = suma de `quantity_done` de `lineas_recepcion_enviadas` contra `numero_items`; con faltantes y `create_backorder` = ask ofrece "Confirmar y crear backorder" / "Confirmar sin backorder"; con always/never, un solo "Confirmar recepción". Siempre está "Imprimir": abre `ModalPrintersList` (lo registra el overlay en `AgenteToolsExecutor.imprimirDocumento`) y vuelve a mostrar la tarjeta.
- Llama `complete_recepcion` (`id_recepcion`, `crear_backorder`). Si responde `tipo_error: LOTE_VENCIDO`, muestra los lotes y, con "Continuar", llama `complete_recepcion/expire` con `confirmar_caducados: true`.
- Al terminar, igual que la pantalla: `end_time_reception` e `is_finish` en la tabla local y `sendTime`.
- La tarjeta de confirmación admite varias opciones (`SolicitudConfirmacion.opciones`); el botón elegido queda en `eleccion.opcion`.

## Captura de pantalla

- En el chat, el botón de pantalla (a la izquierda del campo) adjunta la pantalla que quedó detrás del chat al abrirlo. La pregunta va con la imagen (JPEG, 720 px de ancho, calidad 60) y un bloque `[Contexto de la app]` con la ruta (`Get.currentRoute`) y los errores de los últimos 30 min.
- `showScrollableErrorDialog` (diálogo de error compartido) guarda cada mensaje en `RegistroErroresApp` y, si la burbuja está visible, muestra "Preguntar al asistente": captura con el diálogo visible, lo cierra, abre el chat y pregunta qué significa el error.
- Se captura el `RepaintBoundary` (`CapturaPantalla.clave`) que envuelve la app dentro de `AsistenteCxOverlay`; la burbuja queda fuera.
- Máximo 3 capturas por conversación (límite del proxy); pasado eso, la pregunta va solo con el contexto en texto.
- El proxy guarda la captura 90 días para la revisión en el dashboard (`/v1/captura`).

## Votos y revisión

1. Bajo cada respuesta final hay 👍/👎 (`votos_respuesta.dart`). El 👎 pide un motivo rápido y un comentario opcional (`motivo_dislike_form.dart`) y se manda a `POST /v1/feedback` con el `turnoId` de ese turno.
2. El proxy guarda por turno las herramientas usadas, sus parámetros, un resumen de los resultados y la respuesta (90 días).
3. En el dashboard, **Revisión de respuestas**: se abre el caso, se marca la causa y la respuesta correcta.
4. **Exportar revisados** da un JSON para sumar ejemplos al prompt y probar cambios antes de desplegarlos. El modelo no se reentrena; se mejora con prompt, herramientas y ejemplos.

## Compilar y desplegar

- App: `.fvm/flutter_sdk/bin/flutter run --dart-define-from-file=asistente.local.json`. El archivo está fuera de git y lleva `ASISTENTE_URL` y `ASISTENTE_APP_KEY`. Sin esos valores el asistente no aparece.
- Tests de la app: `.fvm/flutter_sdk/bin/flutter test test/features/asistente_cx --dart-define=ASISTENTE_URL=https://proxy.test --dart-define=ASISTENTE_APP_KEY=k-test`.
- Proxy: `npm test`.
  - Para desplegar: `git archive --format=zip -o ../onpoint-asistente-proxy.zip HEAD` y subir el zip en Easypanel → Source. Subirlo dispara el deploy.
  - Los secretos van en Environment: `ANTHROPIC_API_KEY`, `APP_KEY`, `DASHBOARD_KEY`, `TOKEN_SECRET`, `DAILY_LIMIT_USD`.
- Detalle del proxy (endpoints, límites, variables): `README.md` del proxy.

## Pendientes

- Probar en la CT58 (verificar antes la firma del APK).
- Límite mensual y crédito en la Console de Claude.
- Backend Odoo:
  - endpoint de búsqueda de productos (hoy se usa `search_read`);
  - confirmar si `update_product` acepta campos parciales;
  - que `quant_post` acepte POST (hoy es GET con cuerpo).

## Pedidos de un cliente

`pedidos_de_cliente {cliente, modulo?, pagina?}` (lógica en `data/datasources/pedidos_cliente.dart`).

- Sin `modulo`, la app muestra botones (solo los módulos que el rol puede abrir): Picking por pedido, Packing por pedido y Expedición. Si el rol solo abre uno, se usa directo.
- Con `modulo`, filtra los pendientes por cliente (`cliente`, `contacto_name`, `contacto`, `partner_name`, `proveedor`), sin importar mayúsculas, tildes ni orden de palabras; si coinciden varios clientes los trae todos.
- Páginas de 10, con una lista con barra de avance (`TipoOpcion.pedido`) y una fila "Ver más" (`TipoOpcion.verMas`) que pide la página siguiente. Tocar un pedido abre su detalle con `consultar_documento`.

## Documentos por responsable

`documentos_asignados {filtro: mios|sin_asignar|usuario, usuario?, operacion?, tipo?, pagina?}` (lógica en `data/datasources/documentos_asignados.dart`; la lista paginada común está en `lista_documentos.dart`).

- Responsable: `responsable_id` o `user_id` (número o `[id, nombre]`); nombre en `responsable`, `responsable_name` o `user_name`. "Míos" compara con `PrefUtils.getUserId()`.
- Con `operacion` de varias modalidades, botones para elegir; con una sola (recepción, transferencia, inventario, expedición), lista directo. Las multiusuario no entran (no tienen un responsable).
- Sin `operacion` ni `tipo`: consulta en paralelo todos los tipos que el rol puede abrir y devuelve el conteo por tipo, con un botón por tipo que tiene documentos.

## Abrir un documento en su pantalla

`abrir_documento {tipo, busqueda}`, más el botón "Abrir en …" que aparece en el detalle de un documento (`consultar_documento`).

- Si el documento es de otro usuario, no se abre (`bloqueado`).
- Si no, `AbrirModulo.abrir` (`presentation/utils/abrir_modulo.dart`) prepara el módulo igual que el home (ubicaciones y novedades en recepción, devoluciones, transferencias y conteo), deja el pedido en `AperturaDocumento` (`lib/core/utils/apertura_documento.dart`) y navega con `goToScreen` a la lista del módulo. Eso también cierra el chat.
- Cada una de las 14 listas llama `AperturaDocumento.esperar` en su `initState` (en `build` para las dos sin estado: componentes por pick y conteo). Cuando su lista carga y se estabiliza (~1 s), abre el documento con su propia función de escaneo. Así la asignación del responsable y el inicio salen con los mismos diálogos que al tocarlo.
- El pedido vence a los 25 s si la lista no carga o el documento no aparece.

## Descargas

`descargar_datos {que, completa?}` (tarjeta en `data/datasources/descarga_datos.dart`). Son las mismas descargas de la pantalla de usuario: productos (`ProductosSyncService`), ubicaciones (`GetUserLocations`), novedades (`GetUserNovelties`), terceros (`TercerosDownloadService`) y tipos de empaque (`GetPackagingTypesUseCase`).

- Siempre piden confirmación.
- Productos y ubicaciones traen solo los cambios salvo `completa: true`.
- El avance de productos se ve en la línea de estado del chat (`ejecutar(..., onEstado)`).

## Opciones como botones

`elegir_opcion {opciones: [{texto, detalle?}]}`: entre 2 y 8 botones (`TipoOpcion.modulo`); tocar uno envía su texto. El prompt pide usarla siempre que el agente dé a elegir, en vez de listar las opciones.

## Expedición

`data/datasources/agente_expedicion.dart`, con los casos de uso de expedición:

- `validar_expedicion {busqueda, paquetes?, todos?}`: sin paquetes, muestra los pendientes como botones; con ellos, tarjeta "Validar" y `ValidarMultipleUseCase` (offline queda en cola, como en la pantalla).
- `terminar_expedicion {busqueda}`: `ConfirmarPedidoUseCase`. Con pendientes ofrece "Confirmar con/sin backorder"; si el WMS responde vencidos (`expiry.picking.confirmation`), pide confirmar de nuevo y fuerza.
- Las dos: sin responsable piden asignarse (Confirmar / No); de otro usuario, bloquean.
- `expediciones {texto?, responsable?, usuario?, cliente?, propietario?, zona?, secuencia?, placa?, estado?, orden?, pagina?, detalle?}`: lista de pendientes con avance (paquetes + sueltos validados / total), 10 por página; una sola da la ficha con botones Validar pendientes / Confirmar / Abrir.

## Buscar documentos

`buscar_documentos {operacion, modalidad?, texto?, responsable?, usuario?, tercero?, zona?, bodega?, estado?, orden?, pagina?}` (`data/datasources/filtro_documentos.dart`). Operaciones: picking, packing, recepción, devolución, transferencia e inventario (expedición va por `expediciones`).

- Con modalidad: lista con avance, 10 por página.
- Sin modalidad: consulta las de la operación y muestra un botón por modalidad con resultados (si solo una tiene, su lista directo).
- Recepción y transferencia multiusuario no tienen responsable único: con filtro de responsable se omiten y se avisa.
- El detalle de cada documento va por `consultar_documento`.
