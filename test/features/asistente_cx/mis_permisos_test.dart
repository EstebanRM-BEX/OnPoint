import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/user/domain/entities/user_configuration.dart';

void main() {
  const picking = UserProfile(name: 'Luis', rol: 'picking', manualQuantity: true, hideValidatePicking: false);

  test('sin módulo: las secciones que ve su rol, sin explicaciones', () {
    final r = AgenteToolsExecutor.misPermisosDe(picking, '');
    final titulos = [for (final s in r.respuesta['secciones'] as List) s['titulo']];
    expect(titulos, contains('Permisos Picking'));
    expect(titulos, isNot(contains('Permisos Packing')));
    expect(r.permisos!.secciones, titulos);
    final p = (r.respuesta['secciones'] as List).firstWhere((s) => s['titulo'] == 'Permisos Picking')['permisos'] as List;
    expect(p.firstWhere((x) => x['permiso'] == 'Seleccionar cantidad manual')['valor'], 'sí');
    expect(p.first.containsKey('que_hace'), isFalse);
  });

  test('con módulo: solo esa sección y qué hace cada permiso', () {
    final r = AgenteToolsExecutor.misPermisosDe(picking, 'picking');
    final secciones = r.respuesta['secciones'] as List;
    expect(secciones, hasLength(1));
    expect((secciones.first['permisos'] as List).first['que_hace'], isNotEmpty);
    expect(r.permisos!.secciones, ['Permisos Picking']);
  });

  test('módulo que no ve su rol: nota y sin tarjetas', () {
    final r = AgenteToolsExecutor.misPermisosDe(picking, 'packing');
    expect(r.respuesta['nota'], contains('no aplica'));
    expect(r.permisos, isNull);
  });
}
