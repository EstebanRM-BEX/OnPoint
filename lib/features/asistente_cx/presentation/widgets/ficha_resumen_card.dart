import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/ficha_resumen.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/lista_items_expandible.dart';

/// Ficha corta de producto o ubicación para el inventario rápido.
class FichaResumenCard extends StatelessWidget {
  final FichaResumen ficha;
  const FichaResumenCard({super.key, required this.ficha});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: primaryColorApp.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  switch (ficha.tipo) {
                    TipoFicha.producto => Icons.inventory_2_outlined,
                    TipoFicha.ubicacion => Icons.warehouse_outlined,
                    TipoFicha.transferencia => Icons.swap_horiz_rounded,
                    TipoFicha.documento => Icons.assignment_outlined,
                  },
                  size: 20,
                  color: primaryColorApp,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ficha.titulo,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    for (final l in ficha.lineas)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          l,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    if (ficha.etiqueta != null)
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: primaryColorApp.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          ficha.etiqueta!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: primaryColorApp,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (ficha.items.isNotEmpty) ListaItemsExpandible(items: ficha.items),
        ],
      ),
    );
  }
}
