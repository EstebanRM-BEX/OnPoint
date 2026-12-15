import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/informe_documentos.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/informe_operacion_card.dart';

void main() {
  final recepciones = <Map<String, dynamic>>[
    {
      'name': 'BOD/IN/001',
      'origin': 'PO-77',
      'proveedor': 'Bayer',
      'state': 'assigned',
      'responsable': 'Ana',
      'start_time_reception': '2026-12-08 08:00:00',
      'end_time_reception': '2026-12-08 09:25:00',
      'lineas_recepcion': [
        {'product_name': 'Avicur', 'quantity_ordered': 10, 'quantity_done': 0},
      ],
      'lineas_recepcion_enviadas': [
        {'product_name': 'Avicur', 'quantity_ordered': 5, 'quantity_done': 5, 'observation': 'Caja rota'},
        {'product_name': 'Fertil', 'quantity_ordered': 4, 'quantity_done': 4, 'observation': 'Sin novedad'},
      ],
    },
    {
      'name': 'BOD/IN/002',
      'origin': 'PO-78',
      'proveedor': 'Bayer',
      'state': 'assigned',
      'responsable': 'Luis',
      'lineas_recepcion': [
        {'product_name': 'Fertil', 'quantity_ordered': 2},
        {'product_name': 'Urea', 'quantity_ordered': 1},
      ],
      'lineas_recepcion_enviadas': [],
    },
  ];

  test('informe de un documento: avance, duración, cantidades y novedades', () {
    final r = InformeDocumentos.armar('recepcion_individual', [recepciones.first]);
    expect(r.respuesta['documento'], 'BOD/IN/001');
    expect(r.respuesta['lineas_total'], 3);
    expect(r.respuesta['lineas_procesadas'], 2);
    expect(r.respuesta['duracion'], '1 h 25 min');
    expect(r.respuesta['cantidad_pedida'], 19);
    expect(r.respuesta['cantidad_hecha'], 9);
    expect(r.respuesta['mayores_faltantes'], [
      {'producto': 'Avicur', 'falta': 10},
    ]);
    expect(r.respuesta['novedades'], [
      {'novedad': 'Caja rota', 'lineas': 1},
    ]);
    expect(r.informe.avance, closeTo(66.7, 0.1));
    expect(r.informe.secciones.map((s) => s.titulo), ['Cantidades hechas / pedidas', 'Novedades']);
  });

  test('informe de varios: totales, por responsable, estado y menor avance', () {
    final r = InformeDocumentos.armar('recepcion_individual', recepciones);
    expect(r.respuesta['documentos'], 2);
    expect(r.respuesta['lineas_total'], 5);
    expect(r.respuesta['lineas_procesadas'], 2);
    expect(r.respuesta['por_responsable'], {'Ana': 1, 'Luis': 1});
    expect(r.respuesta['por_estado'], {'assigned': 2});
    expect((r.respuesta['menor_avance'] as List).first['documento'], 'BOD/IN/002');
    expect(r.informe.avance, 40);
    expect(r.informe.secciones.first.titulo, 'Avance por documento (menor primero)');
  });

  test('informeDe: uno con varios candidatos pide elegir; varios con filtro', () {
    final elegir = AgenteToolsExecutor.informeDe('recepcion_individual', recepciones, 'Bayer', varios: false);
    expect(elegir.informe, isNull);
    expect(elegir.opciones.length, 2);

    final filtrado = AgenteToolsExecutor.informeDe('recepcion_individual', recepciones, 'PO-78', varios: true);
    expect(filtrado.informe?.titulo, 'Informe BOD/IN/002');
    expect(filtrado.respuesta['documentos'], 1);

    final ninguno = AgenteToolsExecutor.informeDe('recepcion_individual', recepciones, 'zzz', varios: true);
    expect(ninguno.respuesta['documentos'], 0);
  });

  testWidgets('la tarjeta muestra título, avance y secciones', (tester) async {
    final r = InformeDocumentos.armar('recepcion_individual', recepciones);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: InformeOperacionCard(informe: r.informe))),
    ));
    expect(find.text('Informe Recepción individual'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('Documentos por responsable'), findsOneWidget);
  });
}
