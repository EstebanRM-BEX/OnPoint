/// Últimos errores que la app le mostró al usuario (diálogos de error). El
/// asistente los manda como contexto junto con la captura de pantalla.
class RegistroErroresApp {
  RegistroErroresApp._();

  static const maximo = 5;
  static final List<({DateTime hora, String mensaje})> _errores = [];

  static void registrar(String mensaje, {DateTime? hora}) {
    final m = mensaje.trim();
    if (m.isEmpty) return;
    _errores.add((hora: hora ?? DateTime.now(), mensaje: m.length > 500 ? '${m.substring(0, 500)}…' : m));
    if (_errores.length > maximo) _errores.removeAt(0);
  }

  /// Del más viejo al más nuevo.
  static List<({DateTime hora, String mensaje})> get recientes => List.unmodifiable(_errores);

  static void limpiar() => _errores.clear();
}
