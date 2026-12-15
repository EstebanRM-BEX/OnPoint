import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/voto_respuesta.dart';

/// Qué estuvo mal en la respuesta: un motivo rápido y un comentario opcional.
class MotivoDislikeForm extends StatefulWidget {
  final void Function(MotivoDislike motivo, String? comentario) onEnviar;
  final VoidCallback onCancelar;
  const MotivoDislikeForm({super.key, required this.onEnviar, required this.onCancelar});

  @override
  State<MotivoDislikeForm> createState() => _MotivoDislikeFormState();
}

class _MotivoDislikeFormState extends State<MotivoDislikeForm> {
  MotivoDislike? _motivo;
  final _comentario = TextEditingController();

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motivo = _motivo;
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '¿Qué estuvo mal?',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final m in MotivoDislike.values)
                ChoiceChip(
                  label: Text(m.etiqueta),
                  selected: motivo == m,
                  onSelected: (_) => setState(() => _motivo = m),
                  labelStyle: TextStyle(fontSize: 12, color: motivo == m ? white : const Color(0xFF334155)),
                  selectedColor: primaryColorApp,
                  backgroundColor: const Color(0xFFF1F5F9),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _comentario,
            maxLength: 300,
            maxLines: 2,
            minLines: 1,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              hintText: '¿Cuál era la respuesta correcta? (opcional)',
              hintStyle: TextStyle(fontSize: 12.5),
              isDense: true,
              counterText: '',
              border: OutlineInputBorder(),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: widget.onCancelar, child: const Text('Cancelar')),
              TextButton(
                onPressed: motivo == null
                    ? null
                    : () {
                        final c = _comentario.text.trim();
                        widget.onEnviar(motivo, c.isEmpty ? null : c);
                      },
                child: const Text('Enviar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
