import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/documentos_operacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/ficha_resumen.dart';

void main() {
  final picks = <Map<String, dynamic>>[
    {
      'id': 1,
      'name': 'BOD/PICK/00012',
      'origin': 'SO-4521',
      'proveedor': 'Droguería Central',
      'state': 'assigned',
      'responsable': 'Luis',
      'start_time_transfer': '2026-12-08 08:00:00',
      'lineas_transferencia': [
        {'product_name': 'Avicur', 'quantity_ordered': 3, 'location_name': 'R01N01P22', 'uom': 'UND'},
      ],
      'lineas_transferencia_enviadas': [
        {'product_name': 'Ibuprofeno'},
        {'product_name': 'Acetaminofén'},
        {'product_name': 'Loratadina'},
      ],
    },
    {'id': 2, 'name': 'BOD/PICK/00013', 'origin': 'SO-4522', 'proveedor': 'Farmacia Norte', 'state': 'assigned'},
    {'id': 3, 'name': 'BOD/PICK/00014', 'origin': 'SO-4600', 'proveedor': 'Droguería Central', 'state': 'assigned'},
  ];

  test('documentosDe lee result.result y result.data', () {
    expect(DocumentosOperacion.documentosDe({'result': {'code': 200, 'result': picks}}).length, 3);
    expect(DocumentosOperacion.documentosDe({'result': {'status': 'success', 'data': picks}}).length, 3);
    expect(DocumentosOperacion.documentosDe({'result': {'code': 200}}), isEmpty);
  });

  test('busca por consecutivo, origen o tercero; el exacto gana', () {
    expect(DocumentosOperacion.buscar(picks, 'pick/00013').single['id'], 2);
    expect(DocumentosOperacion.buscar(picks, 'so-4521').single['id'], 1);
    expect(DocumentosOperacion.buscar(picks, 'droguería central').map((d) => d['id']), [1, 3]);
    expect(DocumentosOperacion.buscar(picks, 'nada'), isEmpty);
  });

  test('busca dentro de los pedidos de un batch', () {
    final batches = <Map<String, dynamic>>[
      {
        'name': 'BATCH/001',
        'list_items': [
          {'origin': 'SO-9', 'quantity': 2, 'quantity_separate': 2},
        ],
      },
    ];
    expect(DocumentosOperacion.buscar(batches, 'SO-9').single['name'], 'BATCH/001');
  });

  test('resumen de un pick: líneas, avance, responsable y pendientes', () {
    final r = DocumentosOperacion.resumen('picking_pedido', picks.first);
    expect(r['documento'], 'BOD/PICK/00012');
    expect(r['tipo'], 'Picking por pedido');
    expect(r['total'], 4);
    expect(r['procesadas'], 3);
    expect(r['avance_porcentaje'], 75.0);
    expect(r['responsable'], 'Luis');
    expect(r['tercero'], 'Droguería Central');
    expect(r['inicio'], '2026-12-08 08:00:00');
    expect(r['pendientes'], [
      {'producto': 'Avicur', 'cantidad': 3, 'unidad': 'UND', 'ubicacion': 'R01N01P22'},
    ]);
  });

  test('resumen multiusuario usa progress_percent y pending_tasks', () {
    final r = DocumentosOperacion.resumen('recepcion_multiusuario', {
      'name': 'SES/1',
      'numero_lineas': 10,
      'pending_tasks': 4,
      'progress_percent': 60,
    });
    expect(r['total'], 10);
    expect(r['procesadas'], 6);
    expect(r['avance_porcentaje'], 60.0);
    expect(r['unidad'], 'tareas');
  });

  test('máximo 5 pendientes y cuántas quedaron fuera', () {
    final d = {
      'name': 'X',
      'lineas_recepcion': [for (var i = 0; i < 8; i++) {'product_name': 'P$i'}],
    };
    final r = DocumentosOperacion.resumen('recepcion_individual', d);
    expect((r['pendientes'] as List).length, 5);
    expect(r['pendientes_no_mostradas'], 3);
  });

  test('permiso por rol del módulo; admin y expedición abiertos', () {
    final t = DocumentosOperacion.tipos;
    expect(DocumentosOperacion.bloqueo(t['picking_batch']!, 'picking'), isNull);
    expect(DocumentosOperacion.bloqueo(t['picking_batch']!, 'admin'), isNull);
    expect(DocumentosOperacion.bloqueo(t['expedicion']!, 'packing'), isNull);
    expect(DocumentosOperacion.bloqueo(t['devolucion_batch']!, 'picking'), contains('recepción'));
  });

  test('documentoEncontrado: uno → ficha; varios → opciones; ninguno → nota', () {
    final uno = AgenteToolsExecutor.documentoEncontrado('picking_pedido', picks, 'SO-4521');
    expect(uno.ficha?.tipo, TipoFicha.documento);
    expect(uno.ficha?.etiqueta, '3 de 4 líneas · 75 %');
    expect(uno.ficha?.items.single.cantidad, '3 UND');

    final varios = AgenteToolsExecutor.documentoEncontrado('picking_pedido', picks, 'central');
    expect(varios.respuesta['encontrados'], 2);
    expect(varios.opciones.map((o) => o.titulo), ['BOD/PICK/00012', 'BOD/PICK/00014']);

    final ninguno = AgenteToolsExecutor.documentoEncontrado('picking_pedido', picks, 'zzz');
    expect(ninguno.respuesta['encontrados'], 0);
    expect(ninguno.respuesta['total_pendientes'], 3);
  });

  test('tiempo en curso si no terminó; duración si terminó (calculados en la app)', () {
    DocumentosOperacion.reloj = () => DateTime(2026, 12, 9, 10, 30);
    addTearDown(() => DocumentosOperacion.reloj = DateTime.now);
    final abierto = DocumentosOperacion.resumen('recepcion_individual', {
      'name': 'M0/IN/00037',
      'start_time_reception': '2026-12-07 11:18:38',
    });
    expect(abierto['tiempo_en_curso'], '1 d 23 h');
    expect(abierto['hora_actual_equipo'], '2026-12-09 10:30');
    expect(abierto.containsKey('duracion'), isFalse);
    final cerrado = DocumentosOperacion.resumen('recepcion_individual', {
      'name': 'M0/IN/00038',
      'start_time_reception': '2026-12-09 08:00:00',
      'end_time_reception': '2026-12-09 09:25:00',
    });
    expect(cerrado['duracion'], '1 h 25 min');
    expect(cerrado.containsKey('tiempo_en_curso'), isFalse);
    expect(DocumentosOperacion.duracion(const Duration(minutes: 40)), '40 min');
  });
}
