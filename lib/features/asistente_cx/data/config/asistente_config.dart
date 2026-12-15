/// Configuración del asistente OnPoint (Claude, a través del proxy propio).
///
/// La clave de la API de Claude vive solo en el servidor del proxy. La app
/// manda una clave de aplicación (`ASISTENTE_APP_KEY`) que solo sirve para
/// ese proxy, que además limita el gasto por día y por equipo.
///
/// flutter run --dart-define=ASISTENTE_URL=https://asistente.midominio.com \
///             --dart-define=ASISTENTE_APP_KEY=...
class AsistenteConfig {
  AsistenteConfig._();

  static const String url = String.fromEnvironment('ASISTENTE_URL');
  static const String appKey = String.fromEnvironment('ASISTENTE_APP_KEY');

  /// El asistente solo aparece en builds compilados con URL y clave.
  static bool get habilitado => url.isNotEmpty && appKey.isNotEmpty;
}
