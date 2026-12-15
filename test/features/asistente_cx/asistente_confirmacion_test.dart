import 'package:wms_app/features/asistente_cx/domain/entities/captura_adjunta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/domain/repositories/asistente_cx_repository.dart';
import 'package:wms_app/features/asistente_cx/presentation/bloc/asistente_cx_bloc.dart';

final _cambio = SolicitudConfirmacion(
  titulo: 'Confirmar cambio',
  filas: [FilaConfirmacion('Nombre', 'Nuevo', antes: 'Viejo')],
);

/// Repo falso: pide confirmación y responde según lo que diga el usuario.
class _RepoFalso implements AsistenteCxRepository {
  @override
  Future<RespuestaAgente> enviar(
    String texto, {
    void Function(String estado)? onEstado,
    ConfirmarAccion? confirmar,
    CapturaAdjunta? captura,
  }) async {
    final ok = await confirmar!(_cambio);
    return RespuestaAgente(texto: ok ? 'aplicado' : 'cancelado');
  }

  @override
  Future<void> calificar(String turnoId, VotoRespuesta voto, {MotivoDislike? motivo, String? comentario}) async {}

  @override
  void reiniciar() {}
}

void main() {
  for (final aceptar in [true, false]) {
    test('confirmación ${aceptar ? 'aceptada' : 'cancelada'}', () async {
      final bloc = AsistenteCxBloc(_RepoFalso());
      bloc.add(const EnviarMensajeEvent('cambia el nombre'));

      final pendiente = await bloc.stream.firstWhere((s) => s.confirmacion != null);
      expect(pendiente.confirmacion, _cambio);
      expect(pendiente.esperando, isTrue);

      bloc.add(ResponderConfirmacionEvent(aceptar));
      final fin = await bloc.stream.firstWhere((s) => !s.esperando);
      expect(fin.confirmacion, isNull);
      expect(fin.mensajes.last.texto, aceptar ? 'aplicado' : 'cancelado');
      await bloc.close();
    });
  }
}
