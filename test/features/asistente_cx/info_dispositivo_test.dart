import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';

void main() {
  test('con MAC: device_id tipo MAC y todos los datos', () {
    final r = AgenteToolsExecutor.infoDispositivoDe(
      version: '1.7.11',
      build: '22',
      modelo: 'CT58',
      fabricante: 'Honeywell',
      mac: 'AA:BB',
      deviceId: 'AA:BB',
      servidor: 'https://odoo.x.co',
      usuario: 'Luis',
      rol: 'picking',
    );
    expect(r, {
      'version_app': '1.7.11',
      'build': '22',
      'modelo_equipo': 'CT58',
      'fabricante': 'Honeywell',
      'device_id': 'AA:BB',
      'tipo_device_id': 'MAC',
      'servidor': 'https://odoo.x.co',
      'usuario': 'Luis',
      'rol': 'picking',
    });
  });

  test('sin MAC: IMEI; los vacíos no van', () {
    final r = AgenteToolsExecutor.infoDispositivoDe(
      version: '1.7.11',
      build: '',
      modelo: '',
      fabricante: '',
      mac: '02:00:00:00:00:00',
      deviceId: '3567',
      servidor: '',
      usuario: '',
      rol: '',
    );
    expect(r, {'version_app': '1.7.11', 'device_id': '3567', 'tipo_device_id': 'IMEI'});
  });
}
