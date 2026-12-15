/// Calificación del usuario a una respuesta del asistente.
enum VotoRespuesta {
  like('like'),
  dislike('dislike');

  final String api;
  const VotoRespuesta(this.api);
}

/// Motivo rápido de un dislike (los mismos que acepta el proxy).
enum MotivoDislike {
  datoIncorrecto('dato_incorrecto', 'Dato incorrecto'),
  noEntendio('no_entendio', 'No entendió'),
  incompleta('incompleta', 'Incompleta'),
  otro('otro', 'Otro');

  final String api;
  final String etiqueta;
  const MotivoDislike(this.api, this.etiqueta);
}
