import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';
import 'package:wms_app/features/asistente_cx/presentation/bloc/asistente_cx_bloc.dart';

/// Lista de opciones para tocar (por ejemplo, lotes). Al tocar una se le
/// envía su mensaje al agente, como si el usuario la hubiera escrito.
class OpcionesElegiblesCard extends StatelessWidget {
  final List<OpcionElegible> opciones;
  const OpcionesElegiblesCard({super.key, required this.opciones});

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
          for (var i = 0; i < opciones.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF1F5F9)),
            _fila(context, opciones[i]),
          ],
        ],
      ),
    );
  }

  Widget _fila(BuildContext context, OpcionElegible o) {
    return InkWell(
      onTap: () => context.read<AsistenteCxBloc>().add(EnviarMensajeEvent(o.mensaje)),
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
              child: Icon(
                switch (o.tipo) {
                  TipoOpcion.codigo => Icons.qr_code_2_rounded,
                  TipoOpcion.pedido => Icons.receipt_long_rounded,
                  TipoOpcion.modulo => Icons.widgets_rounded,
                  TipoOpcion.verMas => Icons.expand_more_rounded,
                  TipoOpcion.abrir => Icons.open_in_new_rounded,
                },
                size: 18,
                color: primaryColorApp,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
                  if (o.detalle != null && o.detalle!.isNotEmpty)
                    Text(o.detalle!, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                  if (o.avance case final a?)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (a / 100).clamp(0.0, 1.0),
                                minHeight: 5,
                                backgroundColor: const Color(0xFFE2E8F0),
                                color: a >= 100 ? const Color(0xFF16A34A) : primaryColorApp,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${a.round()}%',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF475569))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }
}
