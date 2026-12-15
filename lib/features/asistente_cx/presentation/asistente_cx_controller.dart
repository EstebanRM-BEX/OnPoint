import 'package:flutter/foundation.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/asistente_cx/data/config/asistente_config.dart';

/// Visibilidad de la burbuja flotante del asistente (por dispositivo, en prefs).
class AsistenteCxController extends ChangeNotifier {
  AsistenteCxController._();
  static final AsistenteCxController instance = AsistenteCxController._();

  bool _visible = false;

  /// Solo se muestra en builds compilados con token y si el usuario no la ocultó.
  bool get visible => AsistenteConfig.habilitado && _visible;

  Future<void> load() async {
    _visible = await PrefUtils.getAsistenteCxVisible();
    notifyListeners();
  }

  Future<void> setVisible(bool value) async {
    _visible = value;
    notifyListeners();
    await PrefUtils.setAsistenteCxVisible(value);
  }
}
