part of 'asistente_cx_bloc.dart';

class AsistenteCxState extends Equatable {
  final List<MensajeAsistente> mensajes;
  final bool esperando;

  /// Qué está haciendo el agente mientras [esperando] ("Pensando…", etc.).
  final String estado;

  /// Cambio que espera la confirmación del usuario (botones en el chat).
  final SolicitudConfirmacion? confirmacion;

  /// Error al guardar un voto (se muestra un aviso corto).
  final String avisoVoto;

  const AsistenteCxState({
    this.mensajes = const [],
    this.esperando = false,
    this.estado = '',
    this.confirmacion,
    this.avisoVoto = '',
  });

  AsistenteCxState copyWith({
    List<MensajeAsistente>? mensajes,
    bool? esperando,
    String? estado,
    SolicitudConfirmacion? Function()? confirmacion,
    String avisoVoto = '',
  }) =>
      AsistenteCxState(
        mensajes: mensajes ?? this.mensajes,
        esperando: esperando ?? this.esperando,
        estado: estado ?? this.estado,
        confirmacion: confirmacion != null ? confirmacion() : this.confirmacion,
        avisoVoto: avisoVoto,
      );

  /// Capturas de pantalla que acepta el proxy por conversación.
  static const maxCapturas = 3;

  int get capturasEnviadas => mensajes.where((m) => m.captura != null).length;
  bool get puedeAdjuntar => capturasEnviadas < maxCapturas;

  @override
  List<Object?> get props => [mensajes, esperando, estado, confirmacion, avisoVoto];
}
