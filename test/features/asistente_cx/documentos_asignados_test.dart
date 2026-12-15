import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/documentos_asignados.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/abrir_modulo.dart';

Map<String, dynamic> _doc(int i, Object? responsableId, [Object? responsable]) => {
      'id': i,
      'name': 'BOD/IN/${i.toString().padLeft(4, '0')}',
      'proveedor': 'Proveedor $i',
      'responsable_id': responsableId,
      'responsable': responsable,
    };

void main() {
  final docs = [
    for (var i = 1; i <= 12; i++) _doc(i, 7, 'Ana Gómez'),
    _doc(20, 9, 'Luis Pérez'),
    _doc(21, false, false),
    _doc(22, 0, ''),
    {'id': 23, 'name': 'BATCH/1', 'user_id': [7, 'Ana Gómez']},
  ];

  test('filtra míos, sin asignar y de otro usuario (id suelto, lista [id, nombre] o false)', () {
    List<Map<String, dynamic>> f(FiltroResponsable fl, [String u = '']) =>
        DocumentosAsignados.filtrar(docs, fl, usuarioId: 7, usuario: u);
    expect(f(FiltroResponsable.mios).length, 13);
    expect(f(FiltroResponsable.sinAsignar).map((d) => d['id']), [21, 22]);
    expect(f(FiltroResponsable.usuario, 'luis perez').map((d) => d['id']), [20]);
    expect(f(FiltroResponsable.usuario, 'gomez').length, 13);
    expect(f(FiltroResponsable.usuario, ''), isEmpty);
  });

  test('lista paginada de 10 con "Ver más" que conserva el filtro', () {
    final mios = DocumentosAsignados.filtrar(docs, FiltroResponsable.mios, usuarioId: 7);
    final r = DocumentosAsignados.pagina('recepcion_individual', mios, FiltroResponsable.mios);
    expect(r.respuesta['total'], 13);
    expect(r.respuesta['restantes'], 3);
    expect(r.opciones.length, 11);
    expect(r.opciones.last.tipo, TipoOpcion.verMas);
    expect(r.opciones.last.mensaje, 'Documentos asignados a mí en Recepción individual (página 2)');
    expect(r.opciones.first.detalle, isNot(contains('Ana')));
  });

  test('sin documentos da la nota', () {
    final r = DocumentosAsignados.pagina('picking_batch', const [], FiltroResponsable.sinAsignar, totalPendientes: 4);
    expect(r.respuesta['total'], 0);
    expect(r.respuesta['nota'], contains('sin asignar'));
  });

  test('resumen: total, por tipo y botones solo de los que tienen documentos', () {
    final r = DocumentosAsignados.resumen(
      {'recepcion_individual': 3, 'picking_batch': 0, 'packing_pedido': 2},
      {'expedicion': 'Sin conexión'},
      FiltroResponsable.mios,
      '',
    );
    expect(r.respuesta['total'], 5);
    expect((r.respuesta['por_tipo'] as Map)['Picking por batch'], 0);
    expect((r.respuesta['no_consultados'] as Map).keys, ['Expedición']);
    expect(r.opciones.map((o) => o.titulo), ['Recepción individual', 'Packing por pedido']);
    expect(r.opciones.first.detalle, '3 documentos');
  });

  test('operaciones: recepción tiene una modalidad, picking varias, sin multiusuario', () {
    expect(DocumentosAsignados.operaciones['recepcion'], ['recepcion_individual']);
    expect(DocumentosAsignados.operaciones['picking']!.length, 5);
    expect(DocumentosAsignados.tipos.any((t) => t.contains('multiusuario')), isFalse);
  });

  test('cada tipo con responsable tiene pantalla para abrirlo desde el chat', () {
    expect(AbrirModulo.rutas.keys.toSet(), DocumentosAsignados.tipos.toSet());
  });
}
