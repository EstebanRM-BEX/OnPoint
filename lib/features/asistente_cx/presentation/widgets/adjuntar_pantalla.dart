import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/captura_pantalla.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/recortar_captura.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/visor_captura.dart';

/// Botón de cámara de la barra del chat: adjunta (o quita) la pantalla de la
/// app que estaba abierta detrás del chat.
class BotonAdjuntarPantalla extends StatelessWidget {
  final ValueNotifier<bool> adjuntar;
  final bool habilitado;
  const BotonAdjuntarPantalla({super.key, required this.adjuntar, required this.habilitado});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: adjuntar,
      builder: (_, activo, __) => IconButton(
        tooltip: habilitado
            ? (activo ? 'Quitar la pantalla' : 'Mandar la pantalla al asistente')
            : 'Máximo 3 capturas por conversación. Empieza una nueva.',
        onPressed: habilitado || activo ? () => adjuntar.value = !activo : null,
        icon: Icon(
          activo ? Icons.screenshot_monitor : Icons.screenshot_monitor_outlined,
          color: activo ? primaryColorApp : const Color(0xFF64748B),
        ),
      ),
    );
  }
}

/// Miniatura de la pantalla adjunta, sobre la barra del chat.
class PantallaAdjuntaChip extends StatelessWidget {
  final PantallaTomada pantalla;
  final VoidCallback onQuitar;
  const PantallaAdjuntaChip({super.key, required this.pantalla, required this.onQuitar});

  void _ver(BuildContext context) => mostrarVisorCaptura(
        context,
        CapturaRecortada(pantalla: pantalla),
        titulo: pantalla.recorte.value == null ? 'Pantalla que se enviará' : 'Recorte que se enviará',
      );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _ver(context),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 56,
                child: CapturaRecortada(pantalla: pantalla),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () => _ver(context),
              child: ValueListenableBuilder<Rect?>(
                valueListenable: pantalla.recorte,
                builder: (_, r, __) => Text.rich(
                  TextSpan(
                    text: r == null ? 'Se enviará esta pantalla con tu pregunta. ' : 'Se enviará solo el recorte. ',
                    children: const [
                      TextSpan(text: 'Ver', style: TextStyle(fontWeight: FontWeight.w600, decoration: TextDecoration.underline)),
                    ],
                  ),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Recortar',
            onPressed: () => mostrarRecorteCaptura(context, pantalla),
            icon: const Icon(Icons.crop_rounded, size: 20, color: primaryColorApp),
          ),
          IconButton(
            tooltip: 'Quitar',
            onPressed: onQuitar,
            icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF94A3B8)),
          ),
        ],
      ),
    );
  }
}
