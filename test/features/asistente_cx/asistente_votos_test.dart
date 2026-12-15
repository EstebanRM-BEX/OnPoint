import 'package:wms_app/features/asistente_cx/domain/entities/captura_adjunta.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/domain/repositories/asistente_cx_repository.dart';
import 'package:wms_app/features/asistente_cx/presentation/bloc/asistente_cx_bloc.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/votos_respuesta.dart';

class _Repo implements AsistenteCxRepository {
  bool falla = false;
  final votos = <(String, VotoRespuesta, MotivoDislike?, String?)>[];

  @override
  Future<RespuestaAgente> enviar(String texto, {void Function(String estado)? onEstado, ConfirmarAccion? confirmar, CapturaAdjunta? captura}) async =>
      const RespuestaAgente(texto: 'listo', turnoId: 't1');

  @override
  Future<void> calificar(String turnoId, VotoRespuesta voto, {MotivoDislike? motivo, String? comentario}) async {
    if (falla) throw Exception('sin red');
    votos.add((turnoId, voto, motivo, comentario));
  }

  @override
  void reiniciar() {}
}

void main() {
  test('la respuesta guarda su turno y el voto se marca y se envía', () async {
    final repo = _Repo();
    final bloc = AsistenteCxBloc(repo)..add(const EnviarMensajeEvent('hola'));
    final s = await bloc.stream.firstWhere((s) => !s.esperando);
    expect(s.mensajes.last.turnoId, 't1');

    bloc.add(const CalificarRespuestaEvent('t1', VotoRespuesta.dislike, motivo: MotivoDislike.incompleta, comentario: 'c'));
    final v = await bloc.stream.firstWhere((s) => s.mensajes.last.voto != null);
    expect(v.mensajes.last.voto, VotoRespuesta.dislike);
    await Future<void>.delayed(Duration.zero);
    expect(repo.votos, [('t1', VotoRespuesta.dislike, MotivoDislike.incompleta, 'c')]);
    await bloc.close();
  });

  test('si no se guarda, vuelve al voto anterior y avisa', () async {
    final repo = _Repo()..falla = true;
    final bloc = AsistenteCxBloc(repo)..add(const EnviarMensajeEvent('hola'));
    await bloc.stream.firstWhere((s) => !s.esperando);
    bloc.add(const CalificarRespuestaEvent('t1', VotoRespuesta.like));
    final fin = await bloc.stream.firstWhere((s) => s.avisoVoto.isNotEmpty);
    expect(fin.mensajes.last.voto, isNull);
    await bloc.close();
  });

  testWidgets('👎 pide motivo antes de enviar', (tester) async {
    final enviados = <(VotoRespuesta, MotivoDislike?, String?)>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VotosRespuesta(
          voto: null,
          onVotar: (v, {motivo, comentario}) => enviados.add((v, motivo, comentario)),
        ),
      ),
    ));
    await tester.tap(find.byTooltip('Mala respuesta'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué estuvo mal?'), findsOneWidget);
    await tester.tap(find.text('Enviar'));
    expect(enviados, isEmpty); // sin motivo no se envía

    await tester.tap(find.text('Dato incorrecto'));
    await tester.enterText(find.byType(TextField), 'eran 12');
    await tester.pump();
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();
    expect(enviados, [(VotoRespuesta.dislike, MotivoDislike.datoIncorrecto, 'eran 12')]);
    expect(find.text('¿Qué estuvo mal?'), findsNothing);

    await tester.tap(find.byTooltip('Buena respuesta'));
    expect(enviados.last, (VotoRespuesta.like, null, null));
  });
}
