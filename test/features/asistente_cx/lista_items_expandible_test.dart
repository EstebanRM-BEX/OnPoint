import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/item_detalle.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/lista_items_expandible.dart';

void main() {
  final items = [for (var i = 1; i <= 7; i++) ItemDetalle('Producto $i', ['Lote L$i'], cantidad: '$i UND')];

  Future<void> montar(WidgetTester tester, List<ItemDetalle> lista) => tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SingleChildScrollView(child: ListaItemsExpandible(items: lista)))),
      );

  testWidgets('muestra 3, despliega todos y vuelve a plegar', (tester) async {
    await montar(tester, items);
    expect(find.textContaining('Producto '), findsNWidgets(3));
    expect(find.text('3 UND'), findsOneWidget);

    await tester.tap(find.text('Ver los 7 productos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Producto '), findsNWidgets(7));
    expect(find.text('Lote L7'), findsOneWidget);

    await tester.tap(find.text('Ver menos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Producto '), findsNWidgets(3));
  });

  testWidgets('con pocos elementos no hay botón', (tester) async {
    await montar(tester, items.take(2).toList());
    expect(find.textContaining('Producto '), findsNWidgets(2));
    expect(find.byType(TextButton), findsNothing);
  });
}
