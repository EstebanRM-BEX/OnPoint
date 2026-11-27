import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/main.dart' show navigatorKey;
import 'package:wms_app/src/presentation/widgets/dialog_error_widget.dart';

/// Varias operaciones que fallan por la misma causa en ráfaga apilaban N
/// diálogos idénticos que había que cerrar con la flecha de atrás.
void main() {
  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          home: const Scaffold(body: Text('host')),
        ),
      );

  testWidgets('el mismo mensaje en ráfaga abre un solo diálogo',
      (tester) async {
    await pump(tester);

    showScrollableErrorDialog('Error local (ensureOwner)');
    showScrollableErrorDialog('Error local (ensureOwner)');
    showScrollableErrorDialog('Error local (ensureOwner)');
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('host'), findsOneWidget);
  });

  testWidgets('tras cerrarlo, el mismo mensaje vuelve a mostrarse',
      (tester) async {
    await pump(tester);

    showScrollableErrorDialog('fallo');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    showScrollableErrorDialog('fallo');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('mensajes distintos sí se muestran', (tester) async {
    await pump(tester);

    showScrollableErrorDialog('uno');
    showScrollableErrorDialog('dos');
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNWidgets(2));
  });
}
