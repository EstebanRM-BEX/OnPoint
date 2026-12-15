import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/escribiendo_indicator.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/mensaje_asistente_bubble.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('un tope de uso se muestra como aviso, no como error', (tester) async {
    await tester.pumpWidget(_app(const MensajeAsistenteBubble(
      mensaje: MensajeAsistente(autor: AutorMensaje.sistema, texto: 'Espera un minuto.', limite: true),
    )));
    expect(find.text('Límite de uso'), findsOneWidget);
    expect(find.byIcon(Icons.hourglass_bottom_rounded), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets('el mensaje del agente quita las viñetas y negritas de markdown', (tester) async {
    await tester.pumpWidget(_app(const MensajeAsistenteBubble(
      mensaje: MensajeAsistente(
        autor: AutorMensaje.agente,
        texto: 'Hay **1405** ubicaciones:\n* M0/Cuarentena\n- M0/Entrada',
        herramientas: ['listar_ubicaciones'],
      ),
    )));

    expect(find.textContaining('**', findRichText: true), findsNothing);
    expect(find.text('M0/Cuarentena', findRichText: true), findsOneWidget);
    expect(find.text('M0/Entrada', findRichText: true), findsOneWidget);
    expect(find.text('Ubicaciones'), findsOneWidget);
  });

  testWidgets('el indicador muestra lo que está haciendo el agente', (tester) async {
    await tester.pumpWidget(_app(const EscribiendoIndicator(estado: 'Consultando ubicaciones…')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Consultando ubicaciones…'), findsOneWidget);
  });
}
