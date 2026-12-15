import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';

/// Botón redondo de dictado. Rojo y latiendo mientras escucha.
class BotonMicrofono extends StatefulWidget {
  final bool escuchando;
  final bool enabled;
  final VoidCallback onTap;

  const BotonMicrofono({
    super.key,
    required this.escuchando,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<BotonMicrofono> createState() => _BotonMicrofonoState();
}

class _BotonMicrofonoState extends State<BotonMicrofono> with SingleTickerProviderStateMixin {
  late final AnimationController _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.escuchando) _pulso.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(BotonMicrofono old) {
    super.didUpdateWidget(old);
    if (widget.escuchando && !_pulso.isAnimating) {
      _pulso.repeat(reverse: true);
    } else if (!widget.escuchando && _pulso.isAnimating) {
      _pulso.stop();
      _pulso.value = 0;
    }
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const rojo = Color(0xFFEF4444);
    final color = widget.escuchando
        ? rojo
        : (widget.enabled ? primaryColorApp : const Color(0xFFCBD5E1));
    return AnimatedBuilder(
      animation: _pulso,
      builder: (_, child) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: widget.escuchando
              ? [
                  BoxShadow(
                    color: rojo.withValues(alpha: 0.45),
                    blurRadius: 4 + 10 * _pulso.value,
                    spreadRadius: 1 + 4 * _pulso.value,
                  ),
                ]
              : null,
        ),
        child: child,
      ),
      child: IconButton(
        tooltip: widget.escuchando ? 'Dejar de escuchar' : 'Hablar',
        onPressed: widget.enabled || widget.escuchando ? widget.onTap : null,
        icon: Icon(
          widget.escuchando ? Icons.stop_rounded : Icons.mic_rounded,
          color: white,
          size: 22,
        ),
      ),
    );
  }
}
