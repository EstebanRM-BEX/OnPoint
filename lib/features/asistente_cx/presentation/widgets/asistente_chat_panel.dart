import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/voz_asistente.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/presentation/bloc/asistente_cx_bloc.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/captura_pantalla.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/adjuntar_pantalla.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/asistente_header.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/confirmacion_cambio_card.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/asistente_input_bar.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/asistente_sugerencias.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/escribiendo_indicator.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/mensaje_asistente_bubble.dart';

/// Panel del chat que se abre desde la burbuja flotante. Lee el
/// [AsistenteCxBloc] del contexto: vive en el overlay, así la conversación
/// se conserva al minimizar.
class AsistenteChatPanel extends StatelessWidget {
  final VoidCallback onCerrar;
  final VozAsistente? voz;

  /// Pantalla de la app que quedó detrás del chat al abrirlo.
  final PantallaTomada? pantalla;

  /// Si la próxima pregunta lleva [pantalla].
  final ValueNotifier<bool>? adjuntarPantalla;
  const AsistenteChatPanel({super.key, required this.onCerrar, this.voz, this.pantalla, this.adjuntarPantalla});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<AsistenteCxBloc>();
    Future<void> enviar(String t) async {
      final p = pantalla;
      final adjuntar = adjuntarPantalla;
      if (p == null || adjuntar == null || !adjuntar.value) return bloc.add(EnviarMensajeEvent(t));
      adjuntar.value = false;
      bloc.add(EnviarMensajeEvent(t, captura: await CapturaPantalla.adjuntar(p)));
    }

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: ColoredBox(
        color: const Color(0xFFF4F6FA),
        // Al terminar la respuesta, AsistenteInputBar oculta el teclado pero
        // conserva el foco para que el escáner de la PDA siga funcionando.
        child: BlocConsumer<AsistenteCxBloc, AsistenteCxState>(
          // Llegó una respuesta nueva del agente: se lee si la voz está activa.
          listenWhen: (a, b) =>
              (b.avisoVoto.isNotEmpty && b.avisoVoto != a.avisoVoto) ||
              (voz != null && b.mensajes.length > a.mensajes.length && b.mensajes.last.autor == AutorMensaje.agente),
          listener: (context, state) {
            if (state.avisoVoto.isNotEmpty) {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(state.avisoVoto)));
              return;
            }
            voz?.hablar(state.mensajes.last.texto);
          },
          builder: (context, state) {
            final mensajes = state.mensajes;
            // Lista invertida: el índice 0 es lo más reciente (indicador o último mensaje).
            final extra = state.esperando ? 1 : 0;

            return Column(
              children: [
                ListenableBuilder(
                  listenable: voz ?? const AlwaysStoppedAnimation(0),
                  builder: (_, __) => AsistenteHeader(
                    esperando: state.esperando,
                    estado: state.estado,
                    onCerrar: onCerrar,
                    onReiniciar: () {
                      voz?.callar();
                      bloc.add(const ReiniciarConversacionEvent());
                    },
                    leerEnVoz: voz?.leerEnVoz,
                    onAlternarVoz: voz?.alternarLectura,
                  ),
                ),
                Expanded(
                  child: mensajes.isEmpty && !state.esperando
                      ? AsistenteSugerencias(onElegir: enviar)
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.all(12),
                          itemCount: mensajes.length + extra,
                          itemBuilder: (_, i) {
                            if (state.esperando && i == 0) {
                              final cambio = state.confirmacion;
                              if (cambio != null) {
                                return ConfirmacionCambioCard(
                                  cambio: cambio,
                                  onResponder: (ok) => bloc.add(ResponderConfirmacionEvent(ok)),
                                  onOpcion: (id) => bloc.add(ResponderConfirmacionEvent(true, opcion: id)),
                                );
                              }
                              return EscribiendoIndicator(estado: state.estado);
                            }
                            final m = mensajes[mensajes.length - 1 - (i - extra)];
                            return MensajeAsistenteBubble(
                              key: m.turnoId == null ? null : ValueKey(m.turnoId),
                              mensaje: m,
                              onVotar: m.turnoId == null
                                  ? null
                                  : (voto, {motivo, comentario}) => bloc.add(CalificarRespuestaEvent(
                                        m.turnoId!,
                                        voto,
                                        motivo: motivo,
                                        comentario: comentario,
                                      )),
                            );
                          },
                        ),
                ),
                AsistenteInputBar(
                  enabled: !state.esperando,
                  onEnviar: enviar,
                  voz: voz,
                  accion: pantalla != null && adjuntarPantalla != null
                      ? BotonAdjuntarPantalla(adjuntar: adjuntarPantalla!, habilitado: state.puedeAdjuntar)
                      : null,
                  adjunto: pantalla != null && adjuntarPantalla != null
                      ? ValueListenableBuilder<bool>(
                          valueListenable: adjuntarPantalla!,
                          builder: (_, activo, __) => activo
                              ? PantallaAdjuntaChip(
                                  pantalla: pantalla!,
                                  onQuitar: () => adjuntarPantalla!.value = false,
                                )
                              : const SizedBox.shrink(),
                        )
                      : null,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
