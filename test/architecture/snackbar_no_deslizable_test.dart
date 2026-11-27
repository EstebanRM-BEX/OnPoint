import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Regla: todo `Get.snackbar(...)` lleva `isDismissible: false`.
///
/// GetX 4.7.x, al descartar un snackbar deslizándolo, programa
/// `Timer(200ms, _controller.reset)`. Si en esos 200 ms el snackbar se cierra
/// sin animación (closeAllSnackbars, navegación, otro snackbar), el controller
/// ya está liberado y `reset()` revienta con "Null check operator used on a
/// null value" en `AnimationController.stop` (Crashlytics 3591986f, 1.7.1–1.7.10,
/// 11 usuarios). Sin deslizamiento el timer nunca se programa; el snackbar se
/// oculta solo al vencer su `duration`.
void main() {
  test('todo Get.snackbar de lib/ tiene isDismissible: false', () {
    final infracciones = <String>[];
    final archivos = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final archivo in archivos) {
      infracciones.addAll(
        snackbarsDeslizables(archivo.readAsStringSync())
            .map((linea) => '${archivo.path}:$linea'),
      );
    }
    expect(
      infracciones,
      isEmpty,
      reason: 'Get.snackbar sin "isDismissible: false" (crash de GetX al '
          'deslizar). Agregar el parámetro.',
    );
  });

  group('snackbarsDeslizables', () {
    test('detecta la llamada sin el parámetro', () {
      expect(snackbarsDeslizables("Get.snackbar('a', 'b');"), [1]);
    });
    test('acepta la llamada con el parámetro, también multilínea', () {
      expect(
        snackbarsDeslizables(
          "Get.snackbar(\n  'a (x)',\n  'b',\n  isDismissible: false,\n);",
        ),
        isEmpty,
      );
    });
    test('ignora llamadas comentadas', () {
      expect(snackbarsDeslizables("// Get.snackbar('a', 'b');"), isEmpty);
    });
  });
}

/// Líneas (1-based) de `Get.snackbar(` cuyos argumentos no incluyen
/// `isDismissible: false`. Cuenta paréntesis ignorando los de strings simples.
List<int> snackbarsDeslizables(String codigo) {
  final lineas = <int>[];
  final llamada = RegExp(r'Get\.snackbar\(');
  for (final m in llamada.allMatches(codigo)) {
    final inicioLinea = codigo.lastIndexOf('\n', m.start) + 1;
    if (codigo.substring(inicioLinea, m.start).trimLeft().startsWith('//')) {
      continue;
    }
    var profundidad = 1;
    var i = m.end;
    String? comilla;
    while (i < codigo.length && profundidad > 0) {
      final c = codigo[i];
      if (comilla != null) {
        if (c == r'\') {
          i++;
        } else if (c == comilla) {
          comilla = null;
        }
      } else if (c == "'" || c == '"') {
        comilla = c;
      } else if (c == '(') {
        profundidad++;
      } else if (c == ')') {
        profundidad--;
      }
      i++;
    }
    final args = codigo.substring(m.end, i);
    if (!RegExp(r'isDismissible\s*:\s*false').hasMatch(args)) {
      lineas.add('\n'.allMatches(codigo.substring(0, m.start)).length + 1);
    }
  }
  return lineas;
}
