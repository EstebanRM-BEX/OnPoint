import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';

void main() {
  final lista = <Map>[
    {'id': 1, 'name': 'M0/Existencias/R01N01P22', 'id_warehouse': 1},
    {'id': 2, 'name': 'M0/Existencias/R01N01P23', 'id_warehouse': 1},
    {'id': 3, 'name': 'B2/Existencias/R01N01P24', 'id_warehouse': 2},
  ];

  test('nombre repetido en la misma bodega (sin importar mayúsculas)', () {
    expect(AgenteToolsExecutor.ubicacionConNombre(lista, 1, 'r01n01p23'), 'M0/Existencias/R01N01P23');
  });

  test('mismo nombre en otra bodega o en la propia ubicación: se permite', () {
    expect(AgenteToolsExecutor.ubicacionConNombre(lista, 1, 'R01N01P24'), isNull);
    expect(AgenteToolsExecutor.ubicacionConNombre(lista, 1, 'R01N01P22'), isNull);
  });
}
