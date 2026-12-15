import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';

/// Título "Productos (n)" / "Ubicaciones (n)" de los resultados en el chat.
class ResultadoSeccionTitulo extends StatelessWidget {
  final String titulo;
  final int total;
  const ResultadoSeccionTitulo({super.key, required this.titulo, required this.total});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Row(
        children: [
          Text(titulo, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: primaryColorApp.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('$total',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: primaryColorApp)),
          ),
        ],
      ),
    );
  }
}
