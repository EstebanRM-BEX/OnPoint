import 'package:flutter/material.dart';

/// Ilustración del robot del asistente (assets/images/robot-ia.png).
/// La imagen trae fondo blanco, así que va sobre superficies blancas.
/// Se decodifica al tamaño mostrado para no cargar el PNG completo
/// (1254 px) en memoria en las PDAs.
class RobotIaIcon extends StatelessWidget {
  static const String asset = 'assets/images/robot-ia.png';

  final double size;
  const RobotIaIcon({super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipOval(
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * dpr).ceil(),
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
