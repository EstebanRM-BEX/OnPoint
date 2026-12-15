import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';

void main() {
  test('mis_bodegas arma la lista desde allowed_warehouses', () {
    final r = AgenteToolsExecutor.misBodegasDe({
      'code': 200,
      'result': {
        'name': 'Luis',
        'rol': 'picking',
        'allowed_warehouses': [
          {'id': 1, 'name': 'Aurofarma'},
          {'id': 4, 'name': 'Bodega Norte'},
        ],
      },
    });
    expect(r, {
      'usuario': 'Luis',
      'rol': 'picking',
      'total_bodegas': 2,
      'bodegas': [
        {'id': 1, 'nombre': 'Aurofarma'},
        {'id': 4, 'nombre': 'Bodega Norte'},
      ],
    });
  });

  test('sin bodegas avisa; error de Odoo pasa tal cual', () {
    final r = AgenteToolsExecutor.misBodegasDe({'result': {'name': 'Ana'}});
    expect(r['total_bodegas'], 0);
    expect(r['nota'], isNotNull);
    expect(AgenteToolsExecutor.misBodegasDe({'error': 'x'}), {'error': 'x'});
  });
}
