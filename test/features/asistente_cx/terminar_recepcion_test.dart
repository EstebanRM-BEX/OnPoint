import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/terminar_recepcion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/confirmacion_cambio_card.dart';

Map<String, dynamic> _recepcion({String? politica, double recibido = 30}) => {
      'id': 37,
      'name': 'M0/IN/00037',
      'warehouse_id': 1,
      'numero_items': 70,
      if (politica != null) 'create_backorder': politica,
      'lineas_recepcion_enviadas': [
        {'quantity_done': recibido},
      ],
    };

List<String> _ids(PlanTerminarRecepcion p) => [for (final o in p.opciones) o.id];

void main() {
  test('con faltantes y política ask: imprimir, con backorder o sin backorder', () {
    final p = PlanTerminarRecepcion.de(_recepcion(politica: 'ask'))!;
    expect(p.faltante, isTrue);
    expect(_ids(p), ['imprimir', 'backorder', 'confirmar']);
    expect(p.backorderPara('backorder'), isTrue);
    expect(p.backorderPara('confirmar'), isFalse);
    expect(p.aviso, contains('menores'));
    expect(p.filas.map((f) => f.valor), contains('30 de 70 unidades'));
  });

  test('sin política se trata como ask', () {
    expect(_ids(PlanTerminarRecepcion.de(_recepcion())!), ['imprimir', 'backorder', 'confirmar']);
  });

  test('always crea backorder solo; never no lo crea; ambos con un solo confirmar', () {
    final always = PlanTerminarRecepcion.de(_recepcion(politica: 'always'))!;
    expect(_ids(always), ['imprimir', 'confirmar']);
    expect(always.backorderPara('confirmar'), isTrue);
    final never = PlanTerminarRecepcion.de(_recepcion(politica: 'never'))!;
    expect(_ids(never), ['imprimir', 'confirmar']);
    expect(never.backorderPara('confirmar'), isFalse);
  });

  test('todo recibido: confirmar sin aviso', () {
    final p = PlanTerminarRecepcion.de(_recepcion(politica: 'ask', recibido: 70))!;
    expect(p.faltante, isFalse);
    expect(p.aviso, isNull);
    expect(_ids(p), ['imprimir', 'confirmar']);
  });

  test('sin id no hay plan', () {
    expect(PlanTerminarRecepcion.de({'name': 'X'}), isNull);
  });

  testWidgets('la tarjeta con opciones muestra los botones y devuelve el elegido', (tester) async {
    final p = PlanTerminarRecepcion.de(_recepcion(politica: 'ask'))!;
    final s = SolicitudConfirmacion(titulo: 'Terminar recepción', filas: p.filas, aviso: p.aviso, opciones: p.opciones);
    String? elegido;
    bool? respuesta;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ConfirmacionCambioCard(cambio: s, onResponder: (ok) => respuesta = ok, onOpcion: (id) => elegido = id),
        ),
      ),
    ));
    expect(find.text('Imprimir'), findsOneWidget);
    expect(find.text('Confirmar y crear backorder'), findsOneWidget);
    expect(find.text('Confirmar sin backorder'), findsOneWidget);
    expect(find.text('Confirmar'), findsNothing);
    await tester.tap(find.text('Confirmar y crear backorder'));
    expect(elegido, 'backorder');
    await tester.tap(find.text('Cancelar'));
    expect(respuesta, isFalse);
  });

  test('responsable: propio, sin asignar (null, 0 o false) u otro usuario', () {
    PlanTerminarRecepcion plan(Object? r) =>
        PlanTerminarRecepcion.de({..._recepcion(), 'responsable_id': r, 'responsable': 'Camilo Mesa'})!;
    expect(plan(7).responsableDe(7), EstadoResponsable.propio);
    expect(plan(9).responsableDe(7), EstadoResponsable.otro);
    expect(plan(9).responsable, 'Camilo Mesa');
    for (final vacio in [null, 0, false]) {
      expect(plan(vacio).responsableDe(7), EstadoResponsable.sinAsignar, reason: '$vacio');
    }
  });

  testWidgets('asignar responsable: botones Confirmar y No', (tester) async {
    final s = SolicitudConfirmacion(
      titulo: 'Asignar responsable',
      filas: const [FilaConfirmacion('Responsable', 'Ana', antes: 'Sin asignar')],
      opciones: const [OpcionConfirmacion('asignar', 'Confirmar')],
      textoCancelar: 'No',
    );
    String? elegido;
    bool? respuesta;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ConfirmacionCambioCard(cambio: s, onResponder: (ok) => respuesta = ok, onOpcion: (id) => elegido = id),
        ),
      ),
    ));
    expect(find.text('Cancelar'), findsNothing);
    await tester.tap(find.text('Confirmar'));
    expect(elegido, 'asignar');
    await tester.tap(find.text('No'));
    expect(respuesta, isFalse);
  });

  test('los errores del servidor no dicen Odoo', () {
    expect(AgenteToolsExecutor.sinOdoo('Odoo Server Error: falló'), 'WMS Server Error: falló');
    expect(AgenteToolsExecutor.sinOdoo('error en odoo'), 'error en WMS');
    expect(AgenteToolsExecutor.sinOdoo('SesionOdooApp'), 'SesionOdooApp');
  });
}
