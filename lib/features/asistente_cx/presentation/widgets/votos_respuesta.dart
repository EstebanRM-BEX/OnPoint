import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/voto_respuesta.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/motivo_dislike_form.dart';

typedef OnVotar = void Function(VotoRespuesta voto, {MotivoDislike? motivo, String? comentario});

/// 👍 / 👎 bajo la respuesta final de un turno. El 👎 abre el motivo rápido
/// con comentario opcional antes de enviarse.
class VotosRespuesta extends StatefulWidget {
  final VotoRespuesta? voto;
  final OnVotar onVotar;
  const VotosRespuesta({super.key, required this.voto, required this.onVotar});

  @override
  State<VotosRespuesta> createState() => _VotosRespuestaState();
}

class _VotosRespuestaState extends State<VotosRespuesta> {
  bool _pidiendoMotivo = false;

  @override
  Widget build(BuildContext context) {
    final voto = widget.voto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _boton(
              icono: voto == VotoRespuesta.like ? Icons.thumb_up_alt : Icons.thumb_up_alt_outlined,
              activo: voto == VotoRespuesta.like,
              etiqueta: 'Buena respuesta',
              onTap: () {
                setState(() => _pidiendoMotivo = false);
                if (voto != VotoRespuesta.like) widget.onVotar(VotoRespuesta.like);
              },
            ),
            const SizedBox(width: 4),
            _boton(
              icono: voto == VotoRespuesta.dislike ? Icons.thumb_down_alt : Icons.thumb_down_alt_outlined,
              activo: voto == VotoRespuesta.dislike || _pidiendoMotivo,
              etiqueta: 'Mala respuesta',
              onTap: () => setState(() => _pidiendoMotivo = !_pidiendoMotivo),
            ),
            if (voto != null && !_pidiendoMotivo) ...[
              const SizedBox(width: 6),
              const Text('Gracias', style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
            ],
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.topLeft,
          child: _pidiendoMotivo
              ? MotivoDislikeForm(
                  onCancelar: () => setState(() => _pidiendoMotivo = false),
                  onEnviar: (motivo, comentario) {
                    setState(() => _pidiendoMotivo = false);
                    widget.onVotar(VotoRespuesta.dislike, motivo: motivo, comentario: comentario);
                  },
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _boton({required IconData icono, required bool activo, required String etiqueta, required VoidCallback onTap}) =>
      Tooltip(
        message: etiqueta,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icono, size: 17, color: activo ? primaryColorApp : const Color(0xFF94A3B8), semanticLabel: etiqueta),
          ),
        ),
      );
}
