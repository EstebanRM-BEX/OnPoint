import 'package:injectable/injectable.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wms_app/core/network/network_guard.dart';
import 'package:wms_app/core/services/configuracion_cache_service.dart';
import 'package:wms_app/core/services/novedades_cache_service.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/packing_pedido/domain/entities/packing_catalogos.dart';
import 'package:wms_app/features/user/domain/entities/user_novelty.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';

/// Lo que el repositorio necesita del resto de la app (sesión, red, reloj y
/// catálogos compartidos), en un solo punto que los tests pueden mockear.
/// Solo lee: no modifica nada compartido.
@lazySingleton
class PackingEntorno {
  final ConfiguracionCacheService configuracionCache;
  final NovedadesCacheService novedadesCache;

  PackingEntorno(this.configuracionCache, this.novedadesCache);

  Future<bool> hayRed() => hasNetwork();

  DateTime ahora() => DateTime.now();

  Future<int> userId() => PrefUtils.getUserId();

  Future<String> userName() => PrefUtils.getUserName();

  /// MAC (o IMEI si la MAC no está disponible) de la PDA.
  Future<String> deviceId() => PrefUtils.getDeviceIdPDA();

  /// Versión de la app (p. ej. "1.7.2").
  Future<String> versionApp() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version;
    } catch (_) {
      return '';
    }
  }

  /// Dueño de los datos locales: empresa + usuario.
  Future<String> owner() async =>
      '${await PrefUtils.getEnterprise()}|${await PrefUtils.getUserId()}';

  Future<ConfigPackingUsuario> configuracion() async {
    final userId = await PrefUtils.getUserId();
    final c = (await configuracionCache.getConfiguration(
      userId,
    ))?.result?.result;
    if (c == null) return ConfigPackingUsuario(userId: userId);
    return ConfigPackingUsuario(
      userId: userId,
      manualQuantityPack: c.manualQuantityPack ?? false,
      manualProductSelectionPack: c.manualProductSelectionPack ?? false,
      locationPackManual: c.locationPackManual ?? false,
      scanProduct: c.scanProduct ?? true,
      showPhotoTemperature: c.showPhotoTemperature ?? false,
      hideValidatePacking: c.hideValidatePacking ?? false,
      manejaTipoEmpaque: c.manejaTipoEmpaquePacking ?? false,
      manejaPeso: c.manejaPesoEmpaquePacking ?? false,
    );
  }

  Future<List<Novedad>> novedades() => novedadesCache.getAll();

  /// Ubicaciones de muelle (is_a_dock), consultadas en SQLite (sin cargar
  /// todo el catálogo de ubicaciones).
  Future<List<UbicacionMuelle>> ubicacionesMuelle() async {
    final muelles = await DataBaseSqlite().ubicacionesRepository.muelles();
    return [
      for (final u in muelles)
        if (u.id != null)
          UbicacionMuelle(
            id: u.id!,
            name: u.name ?? '',
            barcode: u.barcode ?? '',
            warehouseName: u.warehouseName ?? '',
          ),
    ];
  }
}
