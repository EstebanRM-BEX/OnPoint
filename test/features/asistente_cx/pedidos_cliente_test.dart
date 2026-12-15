import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/pedidos_cliente.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/opciones_elegibles_card.dart';

Map<String, dynamic> _pedido(int i, String cliente) => {
      'id': i,
      'name': 'BOD/PICK/${i.toString().padLeft(4, '0')}',
      'contacto_name': cliente,
      'state': 'assigned',
      'responsable': i.isEven ? 'Ana' : false,
      'numero_lineas': 4,
      'numero_items': 10,
    };

void main() {
  final docs = [
    for (var i = 1; i <= 13; i++) _pedido(i, 'AGROVETERINARIA NUTREMAX S.A.S'),
    _pedido(20, 'Nutremax Sucursal Norte'),
    _pedido(21, 'Otro Cliente'),
    {'id': 22, 'name': 'SIN/CLIENTE'},
  ];

  test('filtra por cliente sin importar mayúsculas, tildes ni orden de palabras', () {
    expect(PedidosCliente.filtrar(docs, 'agroveterinaria nutremax').length, 13);
    expect(PedidosCliente.filtrar(docs, 'NUTREMAX').length, 14);
    expect(PedidosCliente.filtrar(docs, 'nutrémax agroveterinaria').length, 13);
    expect(PedidosCliente.filtrar(docs, 'nadie'), isEmpty);
  });

  test('pagina de 10 con "Ver más" y varios clientes que coinciden', () {
    final p1 = PedidosCliente.pagina('picking_pedido', 'nutremax', docs);
    expect(p1.respuesta['total'], 14);
    expect(p1.respuesta['restantes'], 4);
    expect((p1.respuesta['clientes'] as List).length, 2);
    expect((p1.respuesta['pedidos'] as List).length, 10);
    expect(p1.opciones.length, 11);
    expect(p1.opciones.last.tipo, TipoOpcion.verMas);
    expect(p1.opciones.last.mensaje, contains('página 2'));
    expect(p1.opciones.first.mensaje, 'Consulta el documento BOD/PICK/0001 (Picking por pedido)');
    expect(p1.opciones.first.detalle, contains('AGROVETERINARIA'));

    final p2 = PedidosCliente.pagina('picking_pedido', 'nutremax', docs, pagina: 2);
    expect(p2.respuesta['restantes'], isNull);
    expect(p2.opciones.length, 4);
    expect(p2.opciones.any((o) => o.tipo == TipoOpcion.verMas), isFalse);
  });

  test('sin pedidos da la nota', () {
    final r = PedidosCliente.pagina('packing_pedido', 'nadie', docs);
    expect(r.respuesta['total'], 0);
    expect(r.respuesta['nota'], contains('Packing por pedido'));
    expect(r.opciones, isEmpty);
  });

  test('botones de módulo según el rol', () {
    expect(PedidosCliente.botonesModulo('x', 'admin').map((o) => o.titulo),
        ['Picking por pedido', 'Packing por pedido', 'Expedición']);
    expect(PedidosCliente.botonesModulo('x', 'picking').map((o) => o.titulo), ['Picking por pedido', 'Expedición']);
    expect(PedidosCliente.botonesModulo('Nutremax', 'admin').first.mensaje, 'Pedidos de Nutremax en Picking por pedido');
  });

  testWidgets('la lista muestra la barra de avance del pedido', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: OpcionesElegiblesCard(opciones: [
          OpcionElegible(titulo: 'BOD/PICK/0001', mensaje: 'm', tipo: TipoOpcion.pedido, avance: 40),
          OpcionElegible(titulo: 'Ver más (3 restantes)', mensaje: 'm', tipo: TipoOpcion.verMas),
        ]),
      ),
    ));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more_rounded), findsOneWidget);
  });
}
