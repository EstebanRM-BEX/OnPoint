import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Regla: todo `Bloc` de lib/ usa `SafeBlocMixin`.
///
/// `add()` después de `close()` lanza "Cannot add new events after calling
/// close" y Crashlytics lo registra como falla fatal (issue 06aae1e9, 1.7.1–
/// 1.7.7). El mixin descarta esos eventos y deja un log en su lugar
/// (docs/plan_fix_bloc_add_after_close.md).
void main() {
  test('todo Bloc de lib/ usa SafeBlocMixin', () {
    final sinMixin = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) {
          final codigo = f.readAsStringSync();
          return RegExp(r'extends\s+Bloc\s*<').hasMatch(codigo) &&
              !codigo.contains('SafeBlocMixin');
        })
        .map((f) => f.path)
        .toList();

    expect(
      sinMixin,
      isEmpty,
      reason: 'Agregar "with SafeBlocMixin<Evento, Estado>" '
          '(lib/core/bloc/safe_bloc_mixin.dart).',
    );
  });
}
