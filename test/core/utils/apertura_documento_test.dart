import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/core/utils/apertura_documento.dart';

void main() {
  tearDown(AperturaDocumento.cancelar);

  test('el pedido se entrega una sola vez y solo a su tipo', () {
    AperturaDocumento.pedir('recepcion_individual', 'BOD/IN/0001');
    expect(AperturaDocumento.tomar('picking_pedido'), isNull);
    expect(AperturaDocumento.tomar('recepcion_individual'), 'BOD/IN/0001');
    expect(AperturaDocumento.tomar('recepcion_individual'), isNull);
  });

  test('vence', () {
    final t0 = DateTime(2026, 12, 9, 10);
    AperturaDocumento.pedir('conteo_fisico', 'X', ahora: t0);
    expect(AperturaDocumento.tomar('conteo_fisico', ahora: t0.add(const Duration(seconds: 30))), isNull);
  });

  test('espera a que la lista cargue y esté estable, y abre una vez', () {
    fakeAsync((async) {
      var cargada = false;
      final abiertos = <String>[];
      AperturaDocumento.pedir('picking_batch', 'BATCH/7');
      AperturaDocumento.esperar('picking_batch', listo: () => cargada, abrir: abiertos.add, vivo: () => true);
      // Una segunda espera (rebuild de una pantalla sin estado) no duplica.
      AperturaDocumento.esperar('picking_batch', listo: () => cargada, abrir: abiertos.add, vivo: () => true);
      async.elapse(const Duration(seconds: 2));
      expect(abiertos, isEmpty);
      cargada = true;
      async.elapse(const Duration(milliseconds: 600));
      expect(abiertos, isEmpty, reason: 'espera que se estabilice');
      async.elapse(const Duration(seconds: 1));
      expect(abiertos, ['BATCH/7']);
      async.elapse(const Duration(seconds: 5));
      expect(abiertos, ['BATCH/7']);
    });
  });

  test('si la pantalla se cierra, deja de esperar', () {
    fakeAsync((async) {
      var viva = true;
      final abiertos = <String>[];
      AperturaDocumento.pedir('expedicion', 'OUT/1');
      AperturaDocumento.esperar('expedicion', listo: () => true, abrir: abiertos.add, vivo: () => viva);
      viva = false;
      async.elapse(const Duration(seconds: 3));
      expect(abiertos, isEmpty);
    });
  });
}
