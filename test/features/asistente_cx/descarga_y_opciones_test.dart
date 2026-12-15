import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/descarga_datos.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';

void main() {
  test('elegir_opcion: un botón por opción que envía su texto', () {
    final r = AgenteToolsExecutor.elegirOpcion({
      'opciones': [
        {'texto': 'Picking por pedido'},
        {'texto': 'Picking por batch', 'detalle': 'Varios pedidos'},
        'Cluster',
        {'texto': '  '},
      ],
    });
    expect(r.opciones.map((o) => o.titulo), ['Picking por pedido', 'Picking por batch', 'Cluster']);
    expect(r.opciones[1].detalle, 'Varios pedidos');
    expect(r.opciones.first.mensaje, 'Picking por pedido');
    expect(r.opciones.every((o) => o.tipo == TipoOpcion.modulo), isTrue);
    expect(r.respuesta['mostradas'], 3);
  });

  test('elegir_opcion: menos de 2 opciones es error y como máximo 8', () {
    expect(AgenteToolsExecutor.elegirOpcion({'opciones': ['Sí']}).respuesta['error'], isNotNull);
    final muchas = AgenteToolsExecutor.elegirOpcion({'opciones': [for (var i = 0; i < 12; i++) 'Op $i']});
    expect(muchas.opciones.length, 8);
  });

  test('descarga: tipos, modo solo en productos y ubicaciones, tarjeta con "Descargar"', () {
    expect(DescargaDatos.de('otra'), isNull);
    final p = DescargaDatos.de('productos', completa: true)!;
    final s = p.solicitud();
    expect(s.titulo, 'Descargar productos');
    expect(s.filas.map((f) => f.valor), ['Productos', 'Completa (todo)']);
    expect(s.aviso, contains('varios minutos'));
    expect(s.opciones.single.etiqueta, 'Descargar');

    final n = DescargaDatos.de('tipos_empaque')!.solicitud();
    expect(n.titulo, 'Descargar tipos de empaque');
    expect(n.filas.length, 1);
    expect(n.aviso, isNull);
    expect(DescargaDatos.de('ubicaciones')!.solicitud().filas.last.valor, 'Solo cambios');
  });
}
