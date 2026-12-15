import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/permisos_herramientas.dart';
import 'package:wms_app/features/user/domain/entities/user_configuration.dart';

void main() {
  test('admin con editar producto y ubicación: no se oculta nada', () {
    const p = UserProfile(rol: 'admin', updateItemInventory: true, updateLocationInventory: true);
    expect(PermisosHerramientas.ocultas(p), isEmpty);
  });

  test('picking sin editar producto: sin transferencias, conteo ni edición', () {
    const p = UserProfile(rol: 'picking', updateItemInventory: false);
    final ocultas = PermisosHerramientas.ocultas(p);
    expect(ocultas, containsAll(['actualizar_producto', 'registrar_conteo', 'codigo_conteo', 'lotes_de_producto']));
    expect(ocultas, containsAll(PermisosHerramientas.transferencia));
    expect(ocultas, List.of(ocultas)..sort(), reason: 'orden estable para la caché');
  });

  test('transfer: usa transferencias y código de conteo, pero no registra conteos', () {
    const p = UserProfile(rol: 'transfer', updateItemInventory: true, updateLocationInventory: true);
    expect(PermisosHerramientas.ocultas(p), ['registrar_conteo', 'terminar_recepcion']);
    expect(PermisosHerramientas.bloqueo('transferencia_crear', p), isNull);
    expect(PermisosHerramientas.bloqueo('codigo_conteo', p), isNull);
  });

  test('inventory: no crea transferencias; el motivo dice el rol', () {
    const p = UserProfile(rol: 'inventory');
    expect(PermisosHerramientas.bloqueo('registrar_conteo', p), isNull);
    expect(PermisosHerramientas.bloqueo('transferencia_crear', p), contains('inventory'));
    expect(PermisosHerramientas.bloqueo('actualizar_producto', p), contains('Editar producto'));
  });

  test('las consultas no se controlan', () {
    const p = UserProfile(rol: 'picking');
    for (final h in ['consultar_por_codigo_barras', 'buscar_producto', 'mis_permisos', 'ubicacion_mas_cercana']) {
      expect(PermisosHerramientas.bloqueo(h, p), isNull, reason: h);
    }
  });

  test('editar ubicación: solo pide updateLocationInventory, cualquier rol', () {
    expect(PermisosHerramientas.bloqueo('actualizar_ubicacion', const UserProfile(rol: 'picking', updateLocationInventory: true)), isNull);
    expect(
      PermisosHerramientas.bloqueo('actualizar_ubicacion', const UserProfile(rol: 'admin')),
      contains('Editar ubicación'),
    );
    expect(PermisosHerramientas.acciones, contains('actualizar_ubicacion'));
  });

  test('terminar recepción: rol reception o admin y sin ocultar "validar recepción"', () {
    expect(PermisosHerramientas.bloqueo('terminar_recepcion', const UserProfile(rol: 'reception')), isNull);
    expect(PermisosHerramientas.bloqueo('terminar_recepcion', const UserProfile(rol: 'admin')), isNull);
    expect(PermisosHerramientas.bloqueo('terminar_recepcion', const UserProfile(rol: 'picking')), contains('recepción'));
    expect(
      PermisosHerramientas.bloqueo('terminar_recepcion', const UserProfile(rol: 'reception', hideValidateReception: true)),
      contains('Terminar recepción'),
    );
  });
}