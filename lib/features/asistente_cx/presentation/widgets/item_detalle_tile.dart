import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/item_detalle.dart';

/// Un elemento de una lista del chat (por ejemplo, un producto de la
/// transferencia): nombre, detalle debajo y cantidad a la derecha.
class ItemDetalleTile extends StatelessWidget {
  final ItemDetalle item;
  const ItemDetalleTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.titulo,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                ),
                for (final l in item.lineas)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(l, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                  ),
              ],
            ),
          ),
          if (item.cantidad != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: primaryColorApp.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                item.cantidad!,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: primaryColorApp),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
