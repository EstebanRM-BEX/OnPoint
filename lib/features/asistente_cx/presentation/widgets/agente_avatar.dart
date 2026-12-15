import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/robot_ia_icon.dart';

/// Avatar circular del asistente.
class AgenteAvatar extends StatelessWidget {
  final double size;
  final bool sobreFondoOscuro;
  const AgenteAvatar({super.key, this.size = 30, this.sobreFondoOscuro = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: white,
        border: sobreFondoOscuro ? null : Border.all(color: primaryColorApp.withValues(alpha: 0.15)),
      ),
      alignment: Alignment.center,
      child: RobotIaIcon(size: size * 0.85),
    );
  }
}
