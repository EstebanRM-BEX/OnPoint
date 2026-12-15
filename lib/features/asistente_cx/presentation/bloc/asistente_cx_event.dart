part of 'asistente_cx_bloc.dart';

sealed class AsistenteCxEvent extends Equatable {
  const AsistenteCxEvent();
  @override
  List<Object?> get props => [];
}

class EnviarMensajeEvent extends AsistenteCxEvent {
  final String texto;

  /// Captura de la pantalla de la app, si el usuario la adjuntó.
  final CapturaAdjunta? captura;
  const EnviarMensajeEvent(this.texto, {this.captura});
  @override
  List<Object?> get props => [texto, captura];
}

class ReiniciarConversacionEvent extends AsistenteCxEvent {
  const ReiniciarConversacionEvent();
}

/// Respuesta del usuario a la tarjeta de confirmación de un cambio.
class ResponderConfirmacionEvent extends AsistenteCxEvent {
  final bool aceptar;

  /// Botón elegido cuando la tarjeta tiene varias opciones.
  final String? opcion;
  const ResponderConfirmacionEvent(this.aceptar, {this.opcion});
  @override
  List<Object?> get props => [aceptar, opcion];
}

/// Like o dislike del usuario a la respuesta de un turno.
class CalificarRespuestaEvent extends AsistenteCxEvent {
  final String turnoId;
  final VotoRespuesta voto;
  final MotivoDislike? motivo;
  final String? comentario;
  const CalificarRespuestaEvent(this.turnoId, this.voto, {this.motivo, this.comentario});
  @override
  List<Object?> get props => [turnoId, voto, motivo, comentario];
}
