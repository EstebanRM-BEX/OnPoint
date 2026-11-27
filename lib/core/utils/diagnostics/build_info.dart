/// Datos del build inyectados al compilar con `--dart-define`.
///
/// `scripts/build_release.sh` pasa `GIT_SHA` (commit exacto del APK). Sin él
/// queda `dev`: así se distingue en Crashlytics un APK compilado a mano desde
/// una copia sin commitear de uno de release.
class BuildInfo {
  BuildInfo._();

  static const String gitSha =
      String.fromEnvironment('GIT_SHA', defaultValue: 'dev');
}
