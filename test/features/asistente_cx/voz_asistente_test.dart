import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/voz_asistente.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/asistente_input_bar.dart';

void main() {
  test('textoParaVoz quita markdown, viñetas e IDs', () {
    const t = '**Hay 4 novedades:**\n- Averiado (02)\n- Lote L-55 (id 4660)';
    expect(VozAsistente.textoParaVoz(t), 'Hay 4 novedades: Averiado (02) Lote L-55');
  });

  test('textoParaVoz recorta respuestas largas', () {
    final t = 'a' * 900;
    expect(VozAsistente.textoParaVoz(t).length, 501);
  });

  testWidgets('con voz: micrófono si el campo está vacío, enviar si hay texto', (t) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final voz = VozAsistente();
    addTearDown(voz.dispose);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: AsistenteInputBar(enabled: true, onEnviar: (_) {}, voz: voz)),
    ));
    await t.pump();
    expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
    expect(find.byIcon(Icons.send_rounded), findsNothing);

    await t.enterText(find.byType(TextField), 'cuántas novedades hay');
    await t.pump();
    expect(find.byIcon(Icons.mic_rounded), findsNothing);
    expect(find.byIcon(Icons.send_rounded), findsOneWidget);
  });

  testWidgets('sin voz: no aparece el micrófono', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: AsistenteInputBar(enabled: true, onEnviar: (_) {})),
    ));
    await t.pump();
    expect(find.byIcon(Icons.mic_rounded), findsNothing);
  });
}
