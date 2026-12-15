import 'package:wms_app/core/utils/prefs/pref_keys.dart';
import 'package:wms_app/core/utils/prefs/secure_storage_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrefUtils {
  PrefUtils();

  static setEnterprise(String enterprise) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(PrefKeys.enterprise, enterprise);
  }

  static Future<String> getEnterprise() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(PrefKeys.enterprise) ?? "";
  }

  static setIsLoggedIn(bool isLoggedIn) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(PrefKeys.isLoggedIn, isLoggedIn);
  }

  static Future<bool> getIsLoggedIn() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getBool(PrefKeys.isLoggedIn) ?? false;
  }

  /// Elimina el password que versiones anteriores guardaban en SharedPreferences.
  /// El password ahora vive únicamente en SecureStorage.
  static Future<void> removeLegacyPass() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.remove(PrefKeys.pass);
  }

//guardamos la cookie de la ultima petición
  static Future<void> setCookie(String cookie) async {
    await SecureStorage.setCookie(cookie);
    // Limpia el valor legado en texto plano si existía.
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.remove(PrefKeys.cookie);
  }

//obtenemos la cookie de la ultima petición
  static Future<String> getCookie() async {
    final secure = await SecureStorage.getCookie();
    if (secure.isNotEmpty) return secure;
    // Migración: cookie legada en SharedPreferences → SecureStorage.
    SharedPreferences preferences = await SharedPreferences.getInstance();
    final legacy = preferences.getString(PrefKeys.cookie) ?? "";
    if (legacy.isNotEmpty) {
      await SecureStorage.setCookie(legacy);
      await preferences.remove(PrefKeys.cookie);
    }
    return legacy;
  }

  // Guardar la hora actual como última actividad
  static Future<void> saveLastActiveTime() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_active_time', DateTime.now().toIso8601String());
  }

  // Obtener la última hora registrada
  static Future<DateTime?> getLastActiveTime() async {
    final prefs = await SharedPreferences.getInstance();
    final String? timeStr = prefs.getString('last_active_time');
    if (timeStr == null) return null;
    return DateTime.tryParse(timeStr);
  }

  //TODO GUARDAMOS LOS DATOS DE LA PDA

  static Future<void> setMacPDA(String mac) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(PrefKeys.macPDA, mac);
  }

  static Future<String> getMacPDA() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(PrefKeys.macPDA) ?? "";
  }

  static Future<void> setImeiPDA(String imei) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(PrefKeys.imeiPDA, imei);
  }

  static Future<String> getImeiPDA() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(PrefKeys.imeiPDA) ?? "";
  }

  /// device_id que el backend usa para identificar la PDA: MAC, o IMEI si la
  /// MAC está vacía o es la genérica de Android (02:00:00:00:00:00).
  static Future<String> getDeviceIdPDA() async {
    final mac = await getMacPDA();
    if (mac.isNotEmpty && mac != "02:00:00:00:00:00") return mac;
    return getImeiPDA();
  }

  static Future<void> setModeloPDA(String modelo) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(PrefKeys.modeloPDA, modelo);
  }

  static Future<String> getModeloPDA() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(PrefKeys.modeloPDA) ?? "";
  }

  static Future<void> setFabricantePDA(String fabricante) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(PrefKeys.fabricantePDA, fabricante);
  }

  static Future<String> getFabricantePDA() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(PrefKeys.fabricantePDA) ?? "";
  }

//todo guardamos los datos del usuario
//*nombre
  static Future<void> setUserName(String name) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(PrefKeys.user, name);
  }

//*correo
  static Future<void> setUserEmail(String email) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(PrefKeys.email, email);
  }

//*rol
  static Future<void> setUserRol(String rol) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(PrefKeys.rol, rol);
  }

//user id
  static Future<void> setUserId(int id) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setInt(PrefKeys.userId, id);
  }

//obtenemos el id del usuario
  static Future<int> getUserId() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getInt(PrefKeys.userId) ?? 0;
  }

//compañía actual del usuario (user_companies.current_company del login)
  static Future<void> setCompanyId(int id) async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setInt(PrefKeys.companyId, id);
  }

  static Future<int?> getCompanyId() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getInt(PrefKeys.companyId);
  }

//*obtenemos los datos del usuario
  static Future<String> getUserName() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(PrefKeys.user) ?? "";
  }

  static Future<String> getUserEmail() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(PrefKeys.email) ?? "";
  }

  static Future<String> getUserRol() async {
    SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(PrefKeys.rol) ?? "";
  }

  //METODO PARA ELIMINAR LOS DATOS DEL USUARIO
  static Future<void> clearUserData() async {
    await SecureStorage.deleteUserPass();
    await SecureStorage.deleteCookie();
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.remove(PrefKeys.user);
    await preferences.remove(PrefKeys.email);
    await preferences.remove(PrefKeys.pass);
    await preferences.remove(PrefKeys.userId);
    await preferences.remove(PrefKeys.companyId);
    await preferences.remove(PrefKeys.rol);
    await preferences.remove(PrefKeys.isLoggedIn);
  }

  //metodo apra borrar los prefs pero no los de la pda
  static Future<void> clearPrefs() async {
    await SecureStorage.deleteUserPass();
    await SecureStorage.deleteCookie();
    SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.remove(PrefKeys.enterprise);
    await preferences.remove(PrefKeys.cookie);
    await preferences.remove(PrefKeys.isLoggedIn);
    await preferences.remove(PrefKeys.urlWebsite);
    await preferences.remove(PrefKeys.userId);
    await preferences.remove(PrefKeys.companyId);
    await preferences.remove(PrefKeys.user);
    await preferences.remove(PrefKeys.email);
    await preferences.remove(PrefKeys.pass);
    await preferences.remove(PrefKeys.rol);
    // Resetear overlay a visible por defecto al cerrar sesión
    await preferences.remove(PrefKeys.networkOverlayVisible);
  }

  /// Empresa (URL + BD) a la que pertenece el catálogo local de productos.
  /// No se borra al cerrar sesión: el catálogo se conserva entre sesiones.
  static Future<String?> getCatalogEnterprise() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PrefKeys.catalogEnterprise);
  }

  static Future<void> setCatalogEnterprise(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefKeys.catalogEnterprise, value);
  }

  /// `server_time` y `scope` de la última sincronización exitosa del
  /// catálogo; null si no hay (se pide la descarga completa).
  static Future<({String since, String scope})?> getCatalogSync() async {
    final prefs = await SharedPreferences.getInstance();
    final since = prefs.getString(PrefKeys.catalogLastSync);
    final scope = prefs.getString(PrefKeys.catalogScope);
    if (since == null || since.isEmpty || scope == null || scope.isEmpty) {
      return null;
    }
    return (since: since, scope: scope);
  }

  static Future<void> setCatalogSync(String since, String scope) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefKeys.catalogLastSync, since);
    await prefs.setString(PrefKeys.catalogScope, scope);
  }

  static Future<void> clearCatalogSync() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(PrefKeys.catalogLastSync);
    await prefs.remove(PrefKeys.catalogScope);
  }

  /// Empresa (URL + BD) de las ubicaciones guardadas en SQLite; sobrevive al
  /// cierre de sesión, igual que [getCatalogEnterprise].
  static Future<String?> getUbicacionesEnterprise() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(PrefKeys.ubicacionesEnterprise);
  }

  static Future<void> setUbicacionesEnterprise(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefKeys.ubicacionesEnterprise, value);
  }

  /// `server_time`/`scope` de la última sync exitosa de ubicaciones.
  static Future<({String since, String scope})?> getUbicacionesSync() async {
    final prefs = await SharedPreferences.getInstance();
    final since = prefs.getString(PrefKeys.ubicacionesLastSync);
    final scope = prefs.getString(PrefKeys.ubicacionesScope);
    if (since == null || since.isEmpty || scope == null || scope.isEmpty) {
      return null;
    }
    return (since: since, scope: scope);
  }

  static Future<void> setUbicacionesSync(String since, String scope) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(PrefKeys.ubicacionesLastSync, since);
    await prefs.setString(PrefKeys.ubicacionesScope, scope);
  }

  static Future<void> clearUbicacionesSync() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(PrefKeys.ubicacionesLastSync);
    await prefs.remove(PrefKeys.ubicacionesScope);
  }

  static Future<void> setNetworkOverlayVisible(bool visible) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PrefKeys.networkOverlayVisible, visible);
  }

  static Future<bool> getNetworkOverlayVisible() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PrefKeys.networkOverlayVisible) ?? false;
  }

  static Future<void> setAsistenteCxVisible(bool visible) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PrefKeys.asistenteCxVisible, visible);
  }

  /// Burbuja flotante del asistente IA. Visible por defecto.
  static Future<bool> getAsistenteCxVisible() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(PrefKeys.asistenteCxVisible) ?? true;
  }

  static Future<void> clearSession() async {
    await SecureStorage.deleteUserPass();
    await SecureStorage.deleteCookie();
    SharedPreferences preferences = await SharedPreferences.getInstance();

    // 1. Borramos la hora de actividad (CRÍTICO para que no haga loop infinito de logout)
    await preferences.remove('last_active_time');

    // 2. Marcamos al usuario como deslogueado
    await preferences.setBool(PrefKeys.isLoggedIn, false);

    // 3. Limpiamos datos sensibles de la sesión actual
    await preferences.remove(PrefKeys.cookie);
    await preferences.remove(PrefKeys.pass);
    await preferences.remove(PrefKeys.user);
    await preferences.remove(PrefKeys.userId);
    await preferences.remove(PrefKeys.companyId);
    await preferences.remove(PrefKeys.email);
    await preferences.remove(PrefKeys.rol);

    // NOTA: No borramos Enterprise ni datos de la PDA (Mac, Imei)
    // porque esos deben persistir aunque el usuario cierre sesión.
  }
}
