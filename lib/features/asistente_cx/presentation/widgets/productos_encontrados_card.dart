import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/producto_encontrado.dart';
import 'package:wms_app/features/asistente_cx/presentation/bloc/asistente_cx_bloc.dart';
import 'package:wms_app/features/info_rapida/presentation/utils/info_rapida_format.dart';

/// Resultados de una búsqueda por nombre. Al tocar uno, se le pide al
/// agente el detalle de ese producto.
class ProductosEncontradosCard extends StatelessWidget {
  final List<ProductoEncontrado> productos;
  const ProductosEncontradosCard({super.key, required this.productos});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < productos.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF1F5F9)),
            _fila(context, productos[i]),
          ],
        ],
      ),
    );
  }

  Widget _fila(BuildContext context, ProductoEncontrado p) {
    final detalle = [
      if (p.referencia != null) p.referencia!,
      if (p.codigoBarras != null) p.codigoBarras!,
    ].join(' · ');
    final cantidad = p.cantidadDisponible == null
        ? null
        : '${formatCantidad(p.cantidadDisponible!)}${p.unidad == null ? '' : ' ${p.unidad}'}';

    return InkWell(
      onTap: () => context.read<AsistenteCxBloc>().add(
            EnviarMensajeEvent('Muéstrame el producto ${p.nombre} (id ${p.id})'),
          ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: primaryColorApp.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.inventory_2_outlined, size: 18, color: primaryColorApp),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
                  if (detalle.isNotEmpty)
                    Text(detalle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                ],
              ),
            ),
            if (cantidad != null) ...[
              const SizedBox(width: 8),
              Text(cantidad,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF16A34A))),
            ],
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 18, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }
}
