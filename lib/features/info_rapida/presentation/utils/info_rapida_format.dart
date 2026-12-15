/// Formatea cantidades como lo hacía el legacy (que recibía `dynamic` del
/// JSON): enteros sin ".0" y decimales sin el ruido de punto flotante
/// (0.7100000000000001 → 0.71), hasta 4 decimales.
String formatCantidad(num? value) {
  if (value == null) return '0';
  final v = double.parse(value.toStringAsFixed(4));
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toString();
}

/// Devuelve [fallback] si el texto viene vacío (las entities usan `''` en
/// lugar de `null`).
String orDefault(String? value, String fallback) =>
    (value == null || value.trim().isEmpty) ? fallback : value;
