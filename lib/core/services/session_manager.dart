import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:wms_app/core/services/barcodes_inventario_cache_service.dart';
import 'package:wms_app/core/services/configuracion_cache_service.dart';
import 'package:wms_app/core/services/interfaces/i_storage_service.dart';
import 'package:wms_app/core/services/interfaces/i_websocket_service.dart';
import 'package:wms_app/core/services/novedades_cache_service.dart';
import 'package:wms_app/core/services/packing_preservation.dart';
import 'package:wms_app/core/services/productos_sync_service.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/core/utils/widgets/app_restart_widget.dart';
import 'package:wms_app/features/queue/domain/entities/queue_item_entity.dart';
import 'package:wms_app/features/queue/domain/repositories/queue_repository_inter.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';

/// Punto único de cierre de sesión.
///
/// Limpia las tres capas donde vive el estado de la sesión —websocket,
/// preferencias, base de datos— y reinicia el árbol de widgets para que los
/// blocs del root se destruyan y se recreen limpios.
class SessionManager {
  const SessionManager._();

  /// [keepPackingData]: cierre automático (expiración): conserva packing para
  /// no perder productos "Preparado". El logout manual sigue borrando todo.
  static Future<void> closeSession({bool keepPackingData = false}) async {
    try {
      getIt<IWebSocketService>().disconnect();
    } catch (e) {
      debugPrint('⚠️ Error al desconectar websocket en logout: $e');
    }

    if (keepPackingData) await PackingPreservation.markOwner();
    await PrefUtils.clearPrefs();
    getIt<IStorageService>().removeUrlWebsite();
    await DataBaseSqlite().deleteBDCloseSession(keepPacking: keepPackingData);
    invalidateMemoryCaches();
    await PrefUtils.setIsLoggedIn(false);

    // Recrea el árbol: los blocs se cierran y `CheckAuthPage` (initialRoute)
    // vuelve a evaluar la sesión y redirige a 'enterprice'.
    AppRestart.restart();
  }

  /// Los caches son `@lazySingleton` de `getIt`: sobreviven a
  /// [AppRestart.restart] (que solo recrea widgets/blocs). Sin esto, la
  /// siguiente sesión —otro cliente/almacén— lee la lista vieja en memoria
  /// aunque SQLite ya esté vacío.
  ///
  /// Público porque también lo necesita todo borrado de la base de datos
  /// (`DataBaseSqlite.deleteBDCloseSession`), no solo el cierre de sesión: el
  /// botón "Eliminar base de datos" del perfil dejaba estos caches con datos
  /// que ya no existían en SQLite.
  static void invalidateMemoryCaches() {
    getIt<NovedadesCacheService>().invalidate();
    getIt<BarcodesInventarioCacheService>().invalidate();
    getIt<ConfiguracionCacheService>().invalidate();
    ProductosSyncService.instance.reset();
  }

  /// Valida la cola de procesamiento antes de cerrar sesión.
  /// Si hay items pendientes/error/en proceso, muestra diálogo bloqueante.
  static Future<void> closeSessionWithQueueValidation(BuildContext context) async {
    try {
      final queueRepo = getIt<QueueRepositoryInter>();
      final items = await queueRepo.watchAll().first;

      // Filtrar items que necesitan atención
      final itemsBloqueo = items.where((i) =>
        i.status != QueueSyncStatus.done && i.status != QueueSyncStatus.review
      ).toList();

      if (itemsBloqueo.isNotEmpty) {
        // Mostrar diálogo bloqueante
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Elementos en cola de procesamiento'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hay elementos pendientes que no se han enviado al servidor.',
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pendientes: ${itemsBloqueo.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Ver cola'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  // TODO: Procesar cola ahora
                  debugPrint('⚠️ Procesar cola ahora - no implementado');
                },
                child: const Text('Procesar ahora'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  // Borrar cola y cerrar sesión
                  for (final item in items) {
                    await queueRepo.deleteItem(item.id);
                  }
                  await closeSession();
                },
                child: const Text('Cerrar sesión igual'),
              ),
            ],
          ),
        );
        return;
      }

      // Si no hay items bloqueantes, cerrar sesión directamente
      await closeSession();
    } catch (e) {
      debugPrint('⚠️ Error validando cola: $e');
      await closeSession();
    }
  }
}
