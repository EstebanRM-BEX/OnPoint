import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/core/network/reachability_probe.dart';

void main() {
  group('guardedProbe', () {
    test('un error tardío lanzado desde un timer interno no escapa de la zona',
        () async {
      final escaped = <Object>[];

      final result = await runZonedGuarded(
        () => guardedProbe(
          () async {
            // Simula al HttpClient: su timer de connectionTimeout lanza sin
            // que ningún future lo escuche.
            Timer(const Duration(milliseconds: 10), () {
              throw const SocketException('HTTP connection timed out');
            });
            await Future<void>.delayed(const Duration(milliseconds: 50));
            return true;
          },
          hardTimeout: const Duration(seconds: 1),
        ),
        (e, _) => escaped.add(e),
      );

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(escaped, isEmpty, reason: 'el error llegaría a main como fatal');
      expect(result, isFalse);
    });

    test('devuelve el resultado del cuerpo si no hay errores', () async {
      final ok = await guardedProbe(
        () async => true,
        hardTimeout: const Duration(seconds: 1),
      );
      expect(ok, isTrue);
    });

    test('un error del cuerpo devuelve false', () async {
      final ok = await guardedProbe(
        () async => throw const SocketException('down'),
        hardTimeout: const Duration(seconds: 1),
      );
      expect(ok, isFalse);
    });

    test('el hardTimeout corta un cuerpo que nunca termina', () async {
      final ok = await guardedProbe(
        () => Completer<bool>().future,
        hardTimeout: const Duration(milliseconds: 50),
      );
      expect(ok, isFalse);
    });

    test('error tardío después de responder no escapa ni cambia el resultado',
        () async {
      final escaped = <Object>[];
      final result = await runZonedGuarded(
        () => guardedProbe(
          () async {
            Timer(const Duration(milliseconds: 20), () {
              throw const SocketException('tarde');
            });
            return true;
          },
          hardTimeout: const Duration(seconds: 1),
        ),
        (e, _) => escaped.add(e),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(result, isTrue);
      expect(escaped, isEmpty);
    });
  });
}
