import 'package:flutter_bloc/flutter_bloc.dart';

/// Extension para agregar eventos a un BLoC de forma segura.
/// Verifica si el BLoC está cerrado antes de intentar agregar el evento.
extension SafeBlocAdd<E> on Bloc<E, dynamic> {
  /// Agrega un evento de forma segura si el BLoC no está cerrado.
  /// Retorna true si el evento fue agregado, false si no.
  bool addSafe(E event) {
    if (isClosed) {
      return false;
    }
    add(event);
    return true;
  }
}
