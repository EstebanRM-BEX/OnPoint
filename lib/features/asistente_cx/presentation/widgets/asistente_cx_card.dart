import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/data/config/asistente_config.dart';
import 'package:wms_app/features/asistente_cx/presentation/asistente_cx_controller.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/robot_ia_icon.dart';
import 'package:wms_app/features/user/presentation/widgets/config_card.dart';

/// Interruptor de la burbuja flotante del asistente. Solo se ve en builds
/// compilados con token.
class AsistenteCxCard extends StatelessWidget {
  const AsistenteCxCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (!AsistenteConfig.habilitado) return const SizedBox.shrink();
    final controller = AsistenteCxController.instance;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ConfigCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: white,
                  shape: BoxShape.circle,
                  border: Border.all(color: primaryColorApp.withValues(alpha: 0.12)),
                ),
                alignment: Alignment.center,
                child: const RobotIaIcon(size: 34),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Asistente IA (pruebas)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
                    Text(controller.visible ? 'Burbuja flotante visible' : 'Burbuja oculta',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              Switch.adaptive(
                value: controller.visible,
                activeColor: Colors.white,
                activeTrackColor: primaryColorApp,
                onChanged: controller.setVisible,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
