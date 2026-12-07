import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Señales en Crashlytics (no fatales) de las salidas de sesión que el
/// operario vive como "la app me cerró la sesión".
///
/// Cada tipo va a su propio issue (métodos distintos → stack distinto), con
/// custom keys para filtrar por motivo en la consola:
/// - `ForcedEnterpriseRedirect`: el arranque (`CheckAuthPage`) mandó a
///   'enterprice'. Si `es_error_red` = true, es un bug: un fallo de red no
///   debería expulsar.
/// - `SessionTimeoutLogout`: cierre por inactividad (12 h) en primer plano o
///   al volver de segundo plano.
///
/// Para la alerta: Crashlytics → configuración de alertas → "Nuevo problema no
/// fatal" y "Problema con regresión".
class SessionTelemetry {
  const SessionTelemetry._();

  static void forcedEnterpriseRedirect({
    required String motivo,
    String? mensaje,
    bool esErrorRed = false,
  }) {
    debugPrint('🚪 Redirección forzada a enterprise: $motivo · $mensaje');
    if (kDebugMode) return;
    try {
      final c = FirebaseCrashlytics.instance;
      c.setCustomKey('salida_motivo', motivo);
      c.setCustomKey('salida_mensaje', mensaje ?? '');
      c.setCustomKey('salida_es_error_red', esErrorRed);
      c
          .recordError(
            StateError('ForcedEnterpriseRedirect: $motivo'),
            StackTrace.current,
            reason: 'ForcedEnterpriseRedirect',
            fatal: false,
          )
          .whenComplete(() => _limpiar(
              ['salida_motivo', 'salida_mensaje', 'salida_es_error_red']));
    } catch (_) {}
  }

  /// Expiración normal al arrancar (≥12 h sin actividad, p. ej. al abrir la
  /// PDA al día siguiente). No es un fallo: solo breadcrumb, para que aparezca
  /// en "Registros" si después hay un crash, sin abrir un issue propio.
  static void sessionExpiredOnStart() {
    debugPrint('🚪 Sesión expirada al arrancar (≥12 h sin actividad)');
    if (kDebugMode) return;
    try {
      FirebaseCrashlytics.instance
          .log('Sesión expirada al arrancar (≥12 h sin actividad)');
    } catch (_) {}
  }

  static void sessionTimeoutLogout({
    required bool enSegundoPlano,
    required Duration inactividad,
  }) {
    final origen = enSegundoPlano ? 'background' : 'foreground';
    debugPrint('⏱️ Logout por inactividad ($origen, ${inactividad.inMinutes} min)');
    if (kDebugMode) return;
    try {
      final c = FirebaseCrashlytics.instance;
      c.setCustomKey('timeout_origen', origen);
      c.setCustomKey('timeout_minutos', inactividad.inMinutes);
      c
          .recordError(
            StateError('SessionTimeoutLogout: $origen'),
            StackTrace.current,
            reason: 'SessionTimeoutLogout',
            fatal: false,
          )
          .whenComplete(
              () => _limpiar(['timeout_origen', 'timeout_minutos']));
    } catch (_) {}
  }

  /// Las custom keys de Crashlytics viven toda la sesión del proceso: sin
  /// esto, un crash posterior sin relación saldría con `salida_motivo=...`.
  /// Crashlytics no permite borrar una key, así que se vacía.
  static void _limpiar(List<String> keys) {
    try {
      for (final k in keys) {
        FirebaseCrashlytics.instance.setCustomKey(k, '');
      }
    } catch (_) {}
  }
}
