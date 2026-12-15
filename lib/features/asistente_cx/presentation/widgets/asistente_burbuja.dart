import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/robot_ia_icon.dart';

/// Botón redondo de la burbuja flotante. Con [ocupado] muestra un aro que
/// gira: el agente sigue respondiendo aunque el panel esté minimizado.
class AsistenteBurbuja extends StatelessWidget {
  final double size;
  final bool ocupado;
  const AsistenteBurbuja({super.key, required this.size, required this.ocupado});

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: white,
              boxShadow: [BoxShadow(color: Color(0x55075985), blurRadius: 12, offset: Offset(0, 4))],
            ),
            child: Center(child: RobotIaIcon(size: size * 0.85)),
          ),
          if (ocupado)
            SizedBox.square(
              dimension: size,
              child: const CircularProgressIndicator(strokeWidth: 2.5, color: primaryColorApp),
            ),
        ],
      ),
    );
  }
}
