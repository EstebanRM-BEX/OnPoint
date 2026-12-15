import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/ficha_resumen.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/ficha_resumen_card.dart';

void main() {
  testWidgets('la ficha de producto muestra solo nombre, datos y lote', (t) async {
    await t.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: FichaResumenCard(
          ficha: FichaResumen(
            tipo: TipoFicha.producto,
            titulo: '[1889] AVICUR AURO FENBENDAZOL 4%',
            lineas: ['Ref. 1889 · 7709990001112', 'Unidad: KIL'],
            etiqueta: 'Maneja lote · 2 lotes',
          ),
        ),
      ),
    ));
    expect(find.text('[1889] AVICUR AURO FENBENDAZOL 4%'), findsOneWidget);
    expect(find.text('Unidad: KIL'), findsOneWidget);
    expect(find.text('Maneja lote · 2 lotes'), findsOneWidget);
    expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);
  });
}
