import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Errores de Flutter conocidos que no rompen la app y no deben contarse como
/// fatales en Crashlytics (afectan las métricas de "usuarios sin bloqueos").

/// Toque en un ítem de la rueda de selección de fecha (`CupertinoPicker`, la
/// usa `flutter_holo_date_picker`) cuando su controlador no tiene posición
/// asociada: `FixedExtentScrollController.selectedItem` → `ScrollController
/// .position` → `List.single` lanza "Bad state: No element".
///
/// Ocurre dentro del manejador del toque, Flutter lo atrapa y el único efecto
/// es que ese toque no selecciona el ítem; la app sigue funcionando. Se
/// reporta como no fatal para que no cuente como bloqueo.
bool isBenignDatePickerTapError(FlutterErrorDetails details) {
  final exception = details.exception;
  if (exception is! StateError) return false;
  if (!exception.message.contains('No element')) return false;
  final stack = details.stack?.toString() ?? '';
  return stack.contains('_CupertinoPickerState._handleChildTap');
}

/// Error de red que llegó sin capturar a la zona global: conexión caída,
/// timeout, TLS cortado o respuesta HTTP malformada.
///
/// En una PDA con Wi-Fi intermitente pasan todo el tiempo y la app sigue viva
/// (la zona los atrapa). Registrarlos como fatales inflaba "usuarios sin
/// bloqueos" y escondía los cierres reales (ej. SocketException del probe de
/// alcance en 1.7.10). Se siguen registrando, como no fatales, para no perder
/// el rastro de un `await` sin `try`.
bool isNetworkError(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is HandshakeException ||
    error is HttpException ||
    error is TlsException;
