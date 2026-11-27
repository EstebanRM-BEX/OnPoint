import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/core/utils/diagnostics/crash_filters.dart';

void main() {
  group('isNetworkError', () {
    test('errores de red', () {
      expect(isNetworkError(const SocketException('timed out')), isTrue);
      expect(isNetworkError(TimeoutException('x')), isTrue);
      expect(isNetworkError(const HandshakeException('tls')), isTrue);
      expect(isNetworkError(const HttpException('bad')), isTrue);
    });

    test('errores de lógica siguen siendo fatales', () {
      expect(isNetworkError(StateError('No element')), isFalse);
      expect(isNetworkError(TypeError()), isFalse);
      expect(isNetworkError(const FormatException('json')), isFalse);
      expect(isNetworkError(RangeError('x')), isFalse);
    });
  });
}
