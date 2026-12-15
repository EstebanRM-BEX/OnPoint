import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Voz del asistente con lo que trae el teléfono: dictado (voz → texto) y
/// lectura en voz alta de las respuestas. El texto dictado se envía al
/// agente igual que si se hubiera escrito.
class VozAsistente extends ChangeNotifier {
  final SpeechToText _stt;

  /// Lectura en voz alta nativa (`AsistenteTts.kt`). No se usa flutter_tts:
  /// cerraba la app cuando el motor de voz de Google se reconectaba.
  static const _tts = MethodChannel('onpoint/asistente_tts');

  VozAsistente({SpeechToText? stt}) : _stt = stt ?? SpeechToText();

  bool _sttListo = false;
  /// Ya se le pidió leer algo al motor (para no llamar stop sin necesidad).
  bool _ttsUsado = false;
  String? _localeId;

  bool _escuchando = false;
  bool get escuchando => _escuchando;

  /// Leer en voz alta las respuestas del agente (lo activa el usuario).
  bool _leerEnVoz = false;
  bool get leerEnVoz => _leerEnVoz;

  /// Último error de dictado para mostrarle al usuario, o null.
  String? _error;
  String? get error => _error;

  ValueChanged<String>? _onFinal;
  String _ultimo = '';

  Future<bool> _iniciarStt() async {
    if (_sttListo) return true;
    try {
      _sttListo = await _stt.initialize(onStatus: _onStatus, onError: _onError);
    } catch (e) {
      debugPrint('VozAsistente: no se pudo iniciar el dictado: $e');
      _sttListo = false;
    }
    if (_sttListo) _localeId = await _localeEspanol();
    return _sttListo;
  }

  /// Español del dispositivo, prefiriendo Colombia.
  Future<String?> _localeEspanol() async {
    try {
      final ids = (await _stt.locales()).map((l) => l.localeId).toList();
      for (final pref in ['es_CO', 'es-CO', 'es_US', 'es-US', 'es_MX', 'es-MX', 'es_ES', 'es-ES']) {
        if (ids.contains(pref)) return pref;
      }
      return ids.cast<String?>().firstWhere(
            (id) => id!.toLowerCase().startsWith('es'),
            orElse: () => null,
          );
    } catch (_) {
      return null;
    }
  }

  /// Empieza a escuchar. [onParcial] recibe el texto mientras habla y
  /// [onFinal] el texto completo al terminar. Devuelve false si el
  /// teléfono no tiene dictado o el usuario negó el micrófono.
  Future<bool> escuchar({
    required ValueChanged<String> onParcial,
    required ValueChanged<String> onFinal,
  }) async {
    _error = null;
    await callar();
    if (!await _iniciarStt()) {
      _error = 'El dictado por voz no está disponible en este equipo.';
      notifyListeners();
      return false;
    }
    _onFinal = onFinal;
    _ultimo = '';
    _escuchando = true;
    notifyListeners();
    try {
      await _stt.listen(
        localeId: _localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
        onResult: (SpeechRecognitionResult r) {
          _ultimo = r.recognizedWords;
          if (r.finalResult) {
            _terminar();
          } else {
            onParcial(_ultimo);
          }
        },
      );
    } catch (e) {
      _error = 'No se pudo usar el micrófono.';
      _escuchando = false;
      notifyListeners();
      return false;
    }
    return true;
  }

  /// El usuario soltó o volvió a tocar el micrófono: se envía lo dicho.
  Future<void> detener() async {
    if (!_escuchando) return;
    await _stt.stop();
    // Se espera un momento el resultado final; si no llega, va lo parcial.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    _terminar();
  }

  /// Descarta lo dictado sin enviar.
  Future<void> cancelar() async {
    _onFinal = null;
    _escuchando = false;
    notifyListeners();
    await _stt.cancel();
  }

  void _terminar() {
    final cb = _onFinal;
    _onFinal = null;
    if (_escuchando) {
      _escuchando = false;
      notifyListeners();
    }
    final t = _ultimo.trim();
    if (cb != null && t.isNotEmpty) cb(t);
  }

  void _onStatus(String status) {
    if (status == SpeechToText.doneStatus || status == SpeechToText.notListeningStatus) {
      _terminar();
    }
  }

  void _onError(SpeechRecognitionError e) {
    // error_no_match / error_speech_timeout: no dijo nada entendible.
    _error = e.errorMsg.contains('no_match') || e.errorMsg.contains('timeout')
        ? 'No te entendí, intenta de nuevo.'
        : 'Error del dictado: ${e.errorMsg}';
    _onFinal = null;
    _escuchando = false;
    notifyListeners();
  }

  void limpiarError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  void alternarLectura() {
    _leerEnVoz = !_leerEnVoz;
    if (!_leerEnVoz) callar();
    notifyListeners();
  }

  /// Lee [texto] en voz alta si la lectura está activa.
  Future<void> hablar(String texto) async {
    if (!_leerEnVoz || _escuchando) return;
    final limpio = textoParaVoz(texto);
    if (limpio.isEmpty) return;
    _ttsUsado = true;
    try {
      await _tts.invokeMethod<void>('speak', {'text': limpio});
    } catch (e) {
      debugPrint('VozAsistente: no se pudo leer en voz alta: $e');
    }
  }

  Future<void> callar() async {
    if (!_ttsUsado) return;
    try {
      await _tts.invokeMethod<void>('stop');
    } catch (_) {}
  }

  /// Quita el formato del agente (markdown, IDs) para que suene natural.
  @visibleForTesting
  static String textoParaVoz(String t) {
    var s = t
        .replaceAll(RegExp(r'[*_`#>]'), '')
        .replaceAll(RegExp(r'\(\s*id\s*\d+\s*\)', caseSensitive: false), '')
        .replaceAll(RegExp(r'^\s*[-•]\s*', multiLine: true), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (s.length > 500) s = '${s.substring(0, 500)}…';
    return s;
  }

  @override
  void dispose() {
    _stt.cancel();
    callar();
    super.dispose();
  }
}
