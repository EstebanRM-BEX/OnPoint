import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// Captura de la pantalla de la app que el usuario le manda al asistente,
/// con el contexto en texto (pantalla y últimos errores).
class CapturaAdjunta extends Equatable {
  final Uint8List jpeg;
  final String contexto;
  const CapturaAdjunta({required this.jpeg, required this.contexto});

  @override
  List<Object?> get props => [jpeg.length, contexto];
}
