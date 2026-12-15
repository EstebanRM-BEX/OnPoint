import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/asistente_input_bar.dart';

Widget _app(bool enabled, List<String> enviados) => MaterialApp(
      home: Scaffold(
        body: AsistenteInputBar(enabled: enabled, onEnviar: enviados.add),
      ),
    );

void main() {
  testWidgets('el campo queda enfocado al abrir (listo para escanear)', (t) async {
    await t.pumpWidget(_app(true, []));
    await t.pump();
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('Enter físico envía lo escaneado y limpia el campo', (t) async {
    final enviados = <String>[];
    await t.pumpWidget(_app(true, enviados));
    await t.pump();
    await t.enterText(find.byType(TextField), 'R01N01P22');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(enviados, ['R01N01P22']);
    expect(find.text('R01N01P22'), findsNothing);
  });

  testWidgets('lo escaneado mientras responde se envía al terminar', (t) async {
    final enviados = <String>[];
    await t.pumpWidget(_app(false, enviados));
    await t.pump();
    await t.enterText(find.byType(TextField), '7702001234567');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(enviados, isEmpty);

    await t.pumpWidget(_app(true, enviados));
    await t.pump();
    expect(enviados, ['7702001234567']);
  });
}
