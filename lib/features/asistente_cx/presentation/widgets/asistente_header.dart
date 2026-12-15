import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/agente_avatar.dart';
import 'package:wms_app/shared/widgets/onpoint_header_surface.dart';

/// Barra superior del panel del asistente con el estilo OnPoint.
class AsistenteHeader extends StatelessWidget {
  final bool esperando;
  final String estado;
  final VoidCallback onCerrar;
  final VoidCallback onReiniciar;

  /// Lectura en voz alta de las respuestas; null oculta el botón.
  final bool? leerEnVoz;
  final VoidCallback? onAlternarVoz;

  const AsistenteHeader({
    super.key,
    required this.esperando,
    required this.estado,
    required this.onCerrar,
    required this.onReiniciar,
    this.leerEnVoz,
    this.onAlternarVoz,
  });

  @override
  Widget build(BuildContext context) {
    return OnPointHeaderSurface(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
        child: Row(
          children: [
            _boton(Icons.keyboard_arrow_down_rounded, onCerrar, tooltip: 'Minimizar'),
            const SizedBox(width: 12),
            const AgenteAvatar(size: 38, sobreFondoOscuro: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Asistente OnPoint',
                    style: TextStyle(color: white, fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: esperando ? const Color(0xFFFBBF24) : const Color(0xFF4ADE80),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          esperando ? estado : 'En línea · pruebas',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: white.withValues(alpha: 0.85), fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (leerEnVoz != null && onAlternarVoz != null) ...[
              _boton(
                leerEnVoz! ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                onAlternarVoz!,
                tooltip: leerEnVoz!
                    ? 'No leer respuestas en voz alta'
                    : 'Leer respuestas en voz alta',
              ),
              const SizedBox(width: 8),
            ],
            _boton(Icons.refresh, onReiniciar, tooltip: 'Nueva conversación'),
          ],
        ),
      ),
    );
  }

  Widget _boton(IconData icon, VoidCallback onTap, {String? tooltip}) {
    final b = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: white, size: 21),
      ),
    );
    return tooltip == null ? b : Tooltip(message: tooltip, child: b);
  }
}
