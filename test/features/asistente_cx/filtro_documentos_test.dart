import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/filtro_documentos.dart';

void main() {
  final docs = <Map<String, dynamic>>[
    {'name': 'PICK/1', 'contacto_name': 'Nutremax', 'responsable_id': 7, 'responsable': 'Ana', 'zona_entrega': 'Norte',
      'lineas_transferencia': [{'id': 1}], 'lineas_transferencia_enviadas': [{'id': 2}]},
    {'name': 'PICK/2', 'contacto_name': 'Otro', 'lineas_transferencia': [{'id': 3}], 'lineas_transferencia_enviadas': []},
    {'name': 'PICK/3', 'contacto_name': 'Otro', 'responsable_id': 9, 'responsable': 'Luis Pérez',
      'lineas_transferencia': [], 'lineas_transferencia_enviadas': [{'id': 4}]},
  ];
  List<String> nombres(Map<String, dynamic> a) =>
      [for (final d in FiltroDocumentos.filtrar('picking_pedido', docs, a, 7)) '${d['name']}'];

  test('filtros por responsable, tercero, zona y estado', () {
    expect(nombres({'responsable': 'mios'}), ['PICK/1']);
    expect(nombres({'responsable': 'sin_asignar'}), ['PICK/2']);
    expect(nombres({'responsable': 'usuario', 'usuario': 'luis'}), ['PICK/3']);
    expect(nombres({'tercero': 'otro'}), ['PICK/2', 'PICK/3']);
    expect(nombres({'zona': 'norte'}), ['PICK/1']);
    expect(nombres({'estado': 'completo'}), ['PICK/3']);
    expect(nombres({'estado': 'sin_empezar'}), ['PICK/2']);
    expect(nombres({'orden': 'avance'}).first, 'PICK/3');
  });

  test('página con avance y por_estado; resumen con botón por modalidad con datos', () {
    final p = FiltroDocumentos.pagina('picking_pedido', docs, const {'tercero': 'x'}, totalPendientes: 3);
    expect(p.respuesta['por_estado'], {'en_proceso': 1, 'sin_empezar': 1, 'completo': 1});
    expect(p.opciones.length, 3);
    expect(p.opciones.first.avance, 50);
    final r = FiltroDocumentos.resumen('picking', {'picking_pedido': 2, 'picking_batch': 0}, const {}, const {'responsable': 'mios'});
    expect(r.respuesta['total'], 2);
    expect(r.opciones.single.mensaje, 'Buscar pickings en Picking por pedido (responsable: mios)');
  });

  test('operaciones: modalidades, multiusuario sin responsable y avisos', () {
    expect(FiltroDocumentos.operacionDe('packing_consolidado'), 'packing');
    expect(FiltroDocumentos.operacionDe('conteo_fisico'), 'inventario');
    expect(FiltroDocumentos.operaciones['recepcion']!.modalidades, contains('recepcion_multiusuario'));
    expect(FiltroDocumentos.conFiltroResponsable(const {'responsable': 'todos'}), isFalse);
    final r = FiltroDocumentos.resumen('recepcion', {'recepcion_individual': 1}, const {}, const {'responsable': 'mios'},
        omitidas: const ['recepcion_multiusuario']);
    expect(r.respuesta['omitidas'], contains('Recepción multiusuario'));
    expect(r.opciones.single.mensaje, startsWith('Buscar recepciones en Recepción individual'));
    final p = FiltroDocumentos.pagina('transferencia_multiusuario', const [], const {'responsable': 'mios'}, totalPendientes: 4);
    expect(p.respuesta['aviso'], contains('multiusuario'));
  });
}
