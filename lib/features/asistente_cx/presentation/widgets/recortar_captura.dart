import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/captura_pantalla.dart';

/// Abre el recorte de [pantalla] a pantalla completa. Si el usuario toca
/// "Usar recorte", guarda la zona en [PantallaTomada.recorte].
Future<void> mostrarRecorteCaptura(BuildContext context, PantallaTomada pantalla) async {
  final r = await showDialog<Rect?>(
    context: context,
    barrierColor: Colors.black,
    useSafeArea: false,
    routeSettings: const RouteSettings(name: 'asistente_recortar_captura'),
    builder: (_) => RecortarCaptura(imagen: pantalla.imagen, inicial: pantalla.recorte.value),
  );
  if (r != null) pantalla.recorte.value = r.width >= pantalla.imagen.width - 1 && r.height >= pantalla.imagen.height - 1 ? null : r;
}

/// Imagen con un rectángulo que se mueve (arrastrando adentro) y se ajusta
/// (arrastrando las esquinas). Devuelve la zona en píxeles de la imagen.
class RecortarCaptura extends StatefulWidget {
  final ui.Image imagen;
  final Rect? inicial;
  const RecortarCaptura({super.key, required this.imagen, this.inicial});

  /// Lado mínimo del recorte, en píxeles de la imagen.
  static const minimo = 48.0;

  @override
  State<RecortarCaptura> createState() => _RecortarCapturaState();
}

enum _Modo { mover, arribaIzq, arribaDer, abajoIzq, abajoDer }

class _RecortarCapturaState extends State<RecortarCaptura> {
  late Rect _sel = widget.inicial ?? _completa;
  _Modo? _modo;

  Rect get _completa => Rect.fromLTWH(0, 0, widget.imagen.width.toDouble(), widget.imagen.height.toDouble());

  /// Dónde queda la imagen dentro del área disponible (BoxFit.contain).
  ({double escala, Offset origen}) _ajuste(Size area) {
    final iw = widget.imagen.width.toDouble();
    final ih = widget.imagen.height.toDouble();
    final escala = math.min(area.width / iw, area.height / ih);
    return (escala: escala, origen: Offset((area.width - iw * escala) / 2, (area.height - ih * escala) / 2));
  }

  void _inicio(Offset p, Size area) {
    final a = _ajuste(area);
    final s = Rect.fromLTRB(
      a.origen.dx + _sel.left * a.escala,
      a.origen.dy + _sel.top * a.escala,
      a.origen.dx + _sel.right * a.escala,
      a.origen.dy + _sel.bottom * a.escala,
    );
    const toque = 32.0;
    bool cerca(Offset c) => (c - p).distance <= toque;
    _modo = cerca(s.topLeft)
        ? _Modo.arribaIzq
        : cerca(s.topRight)
            ? _Modo.arribaDer
            : cerca(s.bottomLeft)
                ? _Modo.abajoIzq
                : cerca(s.bottomRight)
                    ? _Modo.abajoDer
                    : s.contains(p)
                        ? _Modo.mover
                        : null;
  }

  void _arrastre(Offset delta, Size area) {
    final modo = _modo;
    if (modo == null) return;
    final d = delta / _ajuste(area).escala;
    final c = _completa;
    const m = RecortarCaptura.minimo;
    var r = _sel;
    switch (modo) {
      case _Modo.mover:
        final dx = d.dx.clamp(c.left - r.left, c.right - r.right);
        final dy = d.dy.clamp(c.top - r.top, c.bottom - r.bottom);
        r = r.shift(Offset(dx, dy));
      case _Modo.arribaIzq:
        r = Rect.fromLTRB((r.left + d.dx).clamp(c.left, r.right - m), (r.top + d.dy).clamp(c.top, r.bottom - m), r.right, r.bottom);
      case _Modo.arribaDer:
        r = Rect.fromLTRB(r.left, (r.top + d.dy).clamp(c.top, r.bottom - m), (r.right + d.dx).clamp(r.left + m, c.right), r.bottom);
      case _Modo.abajoIzq:
        r = Rect.fromLTRB((r.left + d.dx).clamp(c.left, r.right - m), r.top, r.right, (r.bottom + d.dy).clamp(r.top + m, c.bottom));
      case _Modo.abajoDer:
        r = Rect.fromLTRB(r.left, r.top, (r.right + d.dx).clamp(r.left + m, c.right), (r.bottom + d.dy).clamp(r.top + m, c.bottom));
    }
    setState(() => _sel = r);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Cancelar',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
                const Expanded(
                  child: Text('Recortar la pantalla', style: TextStyle(color: Colors.white, fontSize: 15)),
                ),
                TextButton(
                  onPressed: () => setState(() => _sel = _completa),
                  child: const Text('Restablecer', style: TextStyle(color: Colors.white70)),
                ),
              ],
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: LayoutBuilder(
                  builder: (_, cons) {
                    final area = cons.biggest;
                    final a = _ajuste(area);
                    return GestureDetector(
                      key: const Key('recorte_area'),
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (e) => _inicio(e.localPosition, area),
                      onPanUpdate: (e) => _arrastre(e.delta, area),
                      onPanEnd: (_) => _modo = null,
                      child: CustomPaint(
                        size: area,
                        painter: _RecortePainter(widget.imagen, _sel, a.escala, a.origen),
                      ),
                    );
                  },
                ),
              ),
            ),
            const Text(
              'Arrastra las esquinas para ajustar y el centro para mover',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: primaryColorApp),
                  onPressed: () => Navigator.of(context).pop(_sel),
                  icon: const Icon(Icons.crop_rounded, size: 18),
                  label: const Text('Usar recorte'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecortePainter extends CustomPainter {
  final ui.Image imagen;
  final Rect sel;
  final double escala;
  final Offset origen;
  _RecortePainter(this.imagen, this.sel, this.escala, this.origen);

  @override
  void paint(Canvas canvas, Size size) {
    final img = Rect.fromLTWH(0, 0, imagen.width.toDouble(), imagen.height.toDouble());
    Rect aPantalla(Rect r) => Rect.fromLTRB(
          origen.dx + r.left * escala,
          origen.dy + r.top * escala,
          origen.dx + r.right * escala,
          origen.dy + r.bottom * escala,
        );
    final destino = aPantalla(img);
    final s = aPantalla(sel);
    canvas.drawImageRect(imagen, img, destino, Paint()..filterQuality = FilterQuality.medium);
    // Oscurece lo que queda fuera del recorte.
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(destino), Path()..addRect(s)),
      Paint()..color = const Color(0xA6000000),
    );
    canvas.drawRect(s, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    final esquina = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const l = 18.0;
    for (final (c, dx, dy) in [
      (s.topLeft, 1.0, 1.0),
      (s.topRight, -1.0, 1.0),
      (s.bottomLeft, 1.0, -1.0),
      (s.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(c, c + Offset(l * dx, 0), esquina);
      canvas.drawLine(c, c + Offset(0, l * dy), esquina);
    }
  }

  @override
  bool shouldRepaint(_RecortePainter old) => old.sel != sel || old.escala != escala || old.imagen != imagen;
}

/// La captura con su recorte aplicado (si hay), para la miniatura y el visor.
class CapturaRecortada extends StatelessWidget {
  final PantallaTomada pantalla;
  const CapturaRecortada({super.key, required this.pantalla});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Rect?>(
      valueListenable: pantalla.recorte,
      builder: (_, r, __) {
        final img = pantalla.imagen;
        final zona = r ?? Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
        return AspectRatio(
          aspectRatio: zona.width / zona.height,
          child: CustomPaint(painter: _ZonaPainter(img, zona)),
        );
      },
    );
  }
}

class _ZonaPainter extends CustomPainter {
  final ui.Image imagen;
  final Rect zona;
  _ZonaPainter(this.imagen, this.zona);

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawImageRect(imagen, zona, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);

  @override
  bool shouldRepaint(_ZonaPainter old) => old.zona != zona || old.imagen != imagen;
}
