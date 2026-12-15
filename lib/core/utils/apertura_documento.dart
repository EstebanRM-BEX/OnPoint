import 'dart:async';

/// Pedido de abrir un documento desde fuera de su lista (el asistente).
///
/// Quien lo pide navega a la lista del módulo y deja el pedido aquí; la lista,
/// en su initState, llama [esperar]: cuando sus datos cargan, abre el
/// documento con su propio flujo (el mismo del escaneo), así la asignación
/// del responsable y el inicio funcionan igual que al tocarlo.
class AperturaDocumento {
  AperturaDocumento._();

  static const vigencia = Duration(seconds: 25);

  static String? _tipo;
  static String? _nombre;
  static DateTime? _hasta;

  /// Tipo para el que ya hay una espera en curso (las pantallas sin estado
  /// llaman [esperar] en cada build).
  static String? _esperando;

  static void pedir(String tipo, String nombre, {DateTime? ahora}) {
    _tipo = tipo;
    _nombre = nombre;
    _hasta = (ahora ?? DateTime.now()).add(vigencia);
  }

  static void cancelar() => _tipo = _nombre = _hasta = _esperando = null;

  /// Si hay un pedido vigente para [tipo], lo entrega (una sola vez).
  static String? tomar(String tipo, {DateTime? ahora}) {
    if (_tipo != tipo || _nombre == null) return null;
    if ((ahora ?? DateTime.now()).isAfter(_hasta!)) {
      cancelar();
      return null;
    }
    final n = _nombre;
    cancelar();
    return n;
  }

  static bool hayPara(String tipo) => _tipo == tipo && _nombre != null;

  /// Espera a que [listo] sea true (datos cargados y estables unos instantes,
  /// para que se cierren los diálogos de carga) y llama [abrir] con el nombre.
  static void esperar(
    String tipo, {
    required bool Function() listo,
    required void Function(String nombre) abrir,
    required bool Function() vivo,
  }) {
    if (!hayPara(tipo) || _esperando == tipo) return;
    _esperando = tipo;
    var estable = 0;
    Timer.periodic(const Duration(milliseconds: 300), (t) {
      if (!vivo() || !hayPara(tipo)) {
        if (_esperando == tipo) _esperando = null;
        return t.cancel();
      }
      if (DateTime.now().isAfter(_hasta!)) {
        cancelar();
        return t.cancel();
      }
      estable = listo() ? estable + 1 : 0;
      if (estable < 3) return;
      t.cancel();
      final n = tomar(tipo);
      if (n != null) abrir(n);
    });
  }
}
