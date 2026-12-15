import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/agente_avatar.dart';

/// Burbuja del agente con tres puntos animados y lo que está haciendo.
class EscribiendoIndicator extends StatefulWidget {
  final String estado;
  const EscribiendoIndicator({super.key, required this.estado});

  @override
  State<EscribiendoIndicator> createState() => _EscribiendoIndicatorState();
}

class _EscribiendoIndicatorState extends State<EscribiendoIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const AgenteAvatar(),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: const BoxDecoration(
              color: white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
              ),
              boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => Row(
                    children: List.generate(3, (i) {
                      // Cada punto sube y se aclara con un desfase.
                      final t = (_c.value - i * 0.18) % 1.0;
                      final fase = t < 0.5 ? t * 2 : (1 - t) * 2;
                      return Transform.translate(
                        offset: Offset(0, -4 * fase),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: primaryColorApp.withValues(alpha: 0.35 + 0.65 * fase),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    widget.estado,
                    key: ValueKey(widget.estado),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
