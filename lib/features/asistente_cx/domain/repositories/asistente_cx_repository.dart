import 'package:wms_app/features/asistente_cx/domain/entities/captura_adjunta.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';

abstract class AsistenteCxRepository {
  /// Envía un mensaje al agente y resuelve las Client functions que pida.
  /// [onEstado] recibe qué está haciendo el agente ("Pensando…",
  /// "Consultando ubicaciones…") para mostrarlo mientras responde.
  /// [confirmar] pide al usuario que apruebe un cambio antes de aplicarlo.
  Future<RespuestaAgente> enviar(
    String texto, {
    void Function(String estado)? onEstado,
    ConfirmarAccion? confirmar,
    CapturaAdjunta? captura,
  });

  /// Califica la respuesta de un turno. Lanza si el proxy no la guardó.
  Future<void> calificar(String turnoId, VotoRespuesta voto, {MotivoDislike? motivo, String? comentario});

  /// Empieza una conversación nueva (otra sesión en CES).
  void reiniciar();
}
