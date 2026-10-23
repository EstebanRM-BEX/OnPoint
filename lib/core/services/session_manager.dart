import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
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
        // Mostrar diálogo bloqueante mejorado
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: primaryColorApp.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.warning_amber_rounded, color: primaryColorApp, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Cola de procesamiento',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tienes elementos que aún no se han enviado al servidor.',
                    style: TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: primaryColorApp.withOpacity(0.05),
                      border: Border.all(color: primaryColorApp.withOpacity(0.2)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.schedule, color: primaryColorApp, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          '${itemsBloqueo.length} elemento${itemsBloqueo.length > 1 ? 's' : ''} pendiente${itemsBloqueo.length > 1 ? 's' : ''}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: primaryColorApp,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '¿Qué deseas hacer?',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
                  ),
                ],
              ),
            ),
            actionsPadding: const EdgeInsets.all(16),
            actions: [
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColorApp,
                        foregroundColor: white,
                      ),
                      icon: const Icon(Icons.list),
                      label: const Text('Ver cola'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        debugPrint('⚠️ Procesar cola ahora - no implementado');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColorApp,
                        foregroundColor: white,
                      ),
                      icon: const Icon(Icons.cloud_upload),
                      label: const Text('Enviar ahora'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        showDialog(
                          context: context,
                          builder: (confirmContext) => AlertDialog(
                            title: const Text('Confirmar'),
                            content: const Text(
                              '¿Está seguro? Se eliminará toda la cola de procesamiento.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(confirmContext),
                                child: const Text('Cancelar'),
                              ),
                              TextButton(
                                onPressed: () async {
                                  Navigator.pop(confirmContext);
                                  for (final item in items) {
                                    await queueRepo.deleteItem(item.id);
                                  }
                                  await closeSession();
                                },
                                child: const Text('Sí, cerrar sesión'),
                              ),
                            ],
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColorApp,
                        foregroundColor: white,
                      ),
                      icon: const Icon(Icons.logout),
                      label: const Text('Cerrar igual'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: primaryColorApp),
                        foregroundColor: primaryColorApp,
                      ),
                      icon: const Icon(Icons.close),
                      label: const Text('Cancelar'),
                    ),
                  ),
                ],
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
