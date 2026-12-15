import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/asistente_remote_data_source.dart' show AsistenteException;
import 'package:wms_app/features/asistente_cx/domain/entities/captura_adjunta.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/domain/repositories/asistente_cx_repository.dart';

part 'asistente_cx_event.dart';
part 'asistente_cx_state.dart';

class AsistenteCxBloc extends Bloc<AsistenteCxEvent, AsistenteCxState> {
  final AsistenteCxRepository _repo;

  /// Se completa cuando el usuario toca Confirmar o Cancelar.
  Completer<bool>? _respuesta;

  AsistenteCxBloc(this._repo) : super(const AsistenteCxState()) {
    on<EnviarMensajeEvent>(_onEnviar);
    on<ReiniciarConversacionEvent>(_onReiniciar);
    on<ResponderConfirmacionEvent>(_onResponder);
    on<CalificarRespuestaEvent>(_onCalificar);
  }

  Future<void> _onEnviar(EnviarMensajeEvent e, Emitter<AsistenteCxState> emit) async {
    final texto = e.texto.trim();
    if (texto.isEmpty || state.esperando) return;

    // El proxy acepta hasta [maxCapturas] por conversación: pasado eso, la
    // pregunta va sin imagen (el contexto en texto sí se manda).
    var captura = e.captura;
    if (captura != null && !state.puedeAdjuntar) {
      captura = null;
    }
    final contexto = e.captura != null && captura == null ? '\n\n${e.captura!.contexto}' : '';

    emit(state.copyWith(
      mensajes: [
        ...state.mensajes,
        MensajeAsistente(autor: AutorMensaje.usuario, texto: texto, captura: captura?.jpeg),
      ],
      esperando: true,
      estado: 'Pensando…',
    ));

    try {
      final r = await _repo.enviar(
        '$texto$contexto',
        captura: captura,
        onEstado: (estado) {
          if (!emit.isDone) emit(state.copyWith(estado: estado));
        },
        confirmar: (cambio) => _pedirConfirmacion(cambio, emit),
      );
      emit(state.copyWith(
        mensajes: [
          ...state.mensajes,
          MensajeAsistente(
            autor: AutorMensaje.agente,
            texto: r.texto,
            herramientas: r.herramientas,
            resultados: r.resultados,
            encontrados: r.encontrados,
            opciones: r.opciones,
            fichas: r.fichas,
            permisos: r.permisos,
            informes: r.informes,
            turnoId: r.turnoId,
          ),
        ],
        esperando: false,
        estado: '',
        confirmacion: () => null,
      ));
    } catch (err) {
      emit(state.copyWith(
        mensajes: [
          ...state.mensajes,
          MensajeAsistente(
            autor: AutorMensaje.sistema,
            texto: '$err',
            limite: err is AsistenteException && err.tope != null,
          ),
        ],
        esperando: false,
        estado: '',
        confirmacion: () => null,
      ));
    }
  }

  Future<bool> _pedirConfirmacion(SolicitudConfirmacion cambio, Emitter<AsistenteCxState> emit) {
    _respuesta?.complete(false);
    final c = _respuesta = Completer<bool>();
    if (!emit.isDone) {
      emit(state.copyWith(estado: 'Esperando tu confirmación…', confirmacion: () => cambio));
    }
    return c.future;
  }

  void _onResponder(ResponderConfirmacionEvent e, Emitter<AsistenteCxState> emit) {
    final c = _respuesta;
    if (c == null || c.isCompleted) return;
    _respuesta = null;
    state.confirmacion?.eleccion.opcion = e.aceptar ? e.opcion : null;
    emit(state.copyWith(
      confirmacion: () => null,
      estado: e.aceptar ? (e.opcion == 'imprimir' ? 'Abriendo impresoras…' : 'Guardando en el WMS…') : 'Cancelando…',
    ));
    c.complete(e.aceptar);
  }

  /// Marca el voto de una vez (la UI responde al instante) y lo manda al
  /// proxy. Si no se guarda, vuelve al voto anterior y avisa.
  Future<void> _onCalificar(CalificarRespuestaEvent e, Emitter<AsistenteCxState> emit) async {
    final i = state.mensajes.indexWhere((m) => m.turnoId == e.turnoId);
    if (i < 0) return;
    final anterior = state.mensajes[i].voto;
    void poner(VotoRespuesta? v, {String aviso = ''}) {
      final idx = state.mensajes.indexWhere((m) => m.turnoId == e.turnoId);
      if (idx < 0 || emit.isDone) return;
      final lista = [...state.mensajes]..[idx] = state.mensajes[idx].conVoto(v);
      emit(state.copyWith(mensajes: lista, avisoVoto: aviso));
    }

    poner(e.voto);
    try {
      await _repo.calificar(e.turnoId, e.voto, motivo: e.motivo, comentario: e.comentario);
    } catch (err) {
      poner(anterior, aviso: '$err');
    }
  }

  void _onReiniciar(ReiniciarConversacionEvent e, Emitter<AsistenteCxState> emit) {
    _respuesta?.complete(false);
    _respuesta = null;
    _repo.reiniciar();
    emit(const AsistenteCxState());
  }

  @override
  Future<void> close() {
    _respuesta?.complete(false);
    return super.close();
  }
}
