import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/lista_items_expandible.dart';

/// Tarjeta en el chat para aprobar un cambio antes de guardarlo en Odoo.
/// El cambio solo se aplica con el botón: un "sí" escrito no basta.
class ConfirmacionCambioCard extends StatelessWidget {
  final SolicitudConfirmacion cambio;
  final ValueChanged<bool> onResponder;

  /// Botón elegido cuando [SolicitudConfirmacion.opciones] no está vacía.
  final ValueChanged<String>? onOpcion;

  const ConfirmacionCambioCard({
    super.key,
    required this.cambio,
    required this.onResponder,
    this.onOpcion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 38, top: 4, bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF59E0B), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_note_rounded,
                size: 20,
                color: Color(0xFFB45309),
              ),
              const SizedBox(width: 6),
              Text(
                cambio.titulo,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB45309),
                ),
              ),
            ],
          ),
          if (cambio.subtitulo != null) ...[
            const SizedBox(height: 6),
            Text(
              cambio.subtitulo!,
              style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
            ),
          ],
          for (final f in cambio.filas)
            _Fila(titulo: f.etiqueta, antes: f.antes, despues: f.valor),
          if (cambio.aviso != null)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFB45309)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(cambio.aviso!, style: const TextStyle(fontSize: 13, color: Color(0xFF78350F))),
                  ),
                ],
              ),
            ),
          if (cambio.items.isNotEmpty) ...[
            if (cambio.tituloItems != null)
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 2),
                child: Text(
                  cambio.tituloItems!,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: primaryColorApp),
                ),
              ),
            ListaItemsExpandible(items: cambio.items, visibles: 5),
          ],
          const SizedBox(height: 12),
          if (cambio.opciones.isNotEmpty) ...[
            for (final o in cambio.opciones)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: o.principal
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: primaryColorApp),
                          onPressed: () => onOpcion?.call(o.id),
                          icon: o.id == 'imprimir' ? const Icon(Icons.print_rounded, size: 18) : const SizedBox.shrink(),
                          label: Text(o.etiqueta),
                        )
                      : OutlinedButton.icon(
                          onPressed: () => onOpcion?.call(o.id),
                          icon: o.id == 'imprimir' ? const Icon(Icons.print_rounded, size: 18) : const SizedBox.shrink(),
                          label: Text(o.etiqueta),
                        ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => onResponder(false),
                child: Text(cambio.textoCancelar),
              ),
            ),
          ] else
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => onResponder(false),
                  child: Text(cambio.textoCancelar),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColorApp,
                  ),
                  onPressed: () => onResponder(true),
                  child: const Text('Confirmar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  final String titulo;
  final String? antes;
  final String despues;
  const _Fila({required this.titulo, this.antes, required this.despues});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 2),
          if (antes != null)
            Text(
              antes!,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF94A3B8),
                decoration: TextDecoration.lineThrough,
              ),
            ),
          Text(
            despues,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}
