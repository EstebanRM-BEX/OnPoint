import 'package:flutter/material.dart';

/// Muestra el texto del agente con un formato mínimo de markdown:
/// viñetas (`* ` o `- `) y negritas (`**texto**`).
class TextoFormateadoAgente extends StatelessWidget {
  final String texto;
  final Color color;
  const TextoFormateadoAgente({super.key, required this.texto, required this.color});

  static final _negrita = RegExp(r'\*\*(.+?)\*\*');

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(color: color, fontSize: 14, height: 1.35);
    final lineas = texto.trim().split('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final linea in lineas) _linea(linea, base),
      ],
    );
  }

  Widget _linea(String linea, TextStyle base) {
    final t = linea.trimRight();
    if (t.trim().isEmpty) return const SizedBox(height: 6);

    final esVineta = RegExp(r'^\s*[*\-•]\s+').hasMatch(t);
    if (!esVineta) return Text.rich(_spans(t, base));

    final contenido = t.replaceFirst(RegExp(r'^\s*[*\-•]\s+'), '');
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2, left: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7, right: 8),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: base.color, shape: BoxShape.circle),
            ),
          ),
          Expanded(child: Text.rich(_spans(contenido, base))),
        ],
      ),
    );
  }

  TextSpan _spans(String t, TextStyle base) {
    final hijos = <TextSpan>[];
    var i = 0;
    for (final m in _negrita.allMatches(t)) {
      if (m.start > i) hijos.add(TextSpan(text: t.substring(i, m.start)));
      hijos.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w700)));
      i = m.end;
    }
    if (i < t.length) hijos.add(TextSpan(text: t.substring(i)));
    return TextSpan(style: base, children: hijos);
  }
}
