import 'package:flutter/foundation.dart';

/// Puente para abrir el asistente desde cualquier parte de la app (por
/// ejemplo, el botón "Preguntar al asistente" de los diálogos de error). El
/// overlay del asistente registra el manejador mientras está montado.
class AsistenteAccesos {
  AsistenteAccesos._();
  static final instance = AsistenteAccesos._();

  /// Captura la pantalla (con el diálogo de error visible), llama a
  /// [cerrarDialogo], abre el chat y envía la pregunta con la captura.
  Future<void> Function(String mensajeError, VoidCallback cerrarDialogo)? _preguntarPorError;

  /// Si la burbuja del asistente está visible y se puede usar.
  bool disponible = false;

  void registrar(Future<void> Function(String, VoidCallback) manejador) => _preguntarPorError = manejador;

  void quitar() {
    _preguntarPorError = null;
    disponible = false;
  }

  bool get puedePreguntar => _preguntarPorError != null && disponible;

  Future<void> preguntarPorError(String mensaje, VoidCallback cerrarDialogo) async {
    final h = _preguntarPorError;
    if (h == null) return cerrarDialogo();
    await h(mensaje, cerrarDialogo);
  }
}
