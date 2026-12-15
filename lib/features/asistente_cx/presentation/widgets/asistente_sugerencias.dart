import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/agente_avatar.dart';

/// Pantalla inicial del chat: saludo y preguntas sugeridas.
class AsistenteSugerencias extends StatelessWidget {
  final ValueChanged<String> onElegir;
  const AsistenteSugerencias({super.key, required this.onElegir});

  static const _sugerencias = [
    (Icons.inventory_2_outlined, 'Quiero ver la información de un producto'),
    (Icons.fact_check_outlined, 'Quiero hacer un inventario rápido'),
    (Icons.swap_horiz_rounded, 'Quiero hacer una transferencia'),
    (Icons.help_outline, '¿Qué puedes hacer?'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      child: Column(
        children: [
          const AgenteAvatar(size: 64),
          const SizedBox(height: 14),
          const Text(
            'Hola, soy tu asistente de bodega',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pregúntame por un producto, una ubicación o sus existencias. Consulto el WMS con tu sesión.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
          ),
          const SizedBox(height: 22),
          for (final (icono, texto) in _sugerencias)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onElegir(texto),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Icon(icono, size: 18, color: primaryColorApp),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            texto,
                            style: const TextStyle(fontSize: 13.5, color: Color(0xFF1E293B), fontWeight: FontWeight.w500),
                          ),
                        ),
                        const Icon(Icons.north_east, size: 15, color: Color(0xFF94A3B8)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
