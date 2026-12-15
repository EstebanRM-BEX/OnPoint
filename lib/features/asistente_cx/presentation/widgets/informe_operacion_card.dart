import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/informe_operacion.dart';

/// Informe de documentos de operación en el chat: dona de avance,
/// indicadores y secciones con barras. Dibujado a mano (sin librerías de
/// gráficas) para no pesar en la PDA.
class InformeOperacionCard extends StatelessWidget {
  final InformeOperacion informe;
  const InformeOperacionCard({super.key, required this.informe});

  static const _borde = Color(0xFFE2E8F0);
  static const _gris = Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (informe.avance != null) ...[
                _DonaAvance(avance: informe.avance!),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      informe.titulo,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    if (informe.subtitulo.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(informe.subtitulo, style: const TextStyle(fontSize: 12, color: _gris)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (informe.indicadores.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final i in informe.indicadores) _Indicador(indicador: i)],
            ),
          ],
          for (final s in informe.secciones)
            if (s.barras.isNotEmpty || s.lineas.isNotEmpty) _Seccion(seccion: s),
        ],
      ),
    );
  }
}

class _Indicador extends StatelessWidget {
  final IndicadorInforme indicador;
  const _Indicador({required this.indicador});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: primaryColorApp.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(indicador.etiqueta, style: const TextStyle(fontSize: 10, color: InformeOperacionCard._gris)),
          Text(indicador.valor, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  final SeccionInforme seccion;
  const _Seccion({required this.seccion});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(seccion.titulo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final b in seccion.barras) _Barra(barra: b),
          for (final l in seccion.lineas)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l, style: const TextStyle(fontSize: 11, color: InformeOperacionCard._gris)),
            ),
        ],
      ),
    );
  }
}

class _Barra extends StatelessWidget {
  final BarraInforme barra;
  const _Barra({required this.barra});

  @override
  Widget build(BuildContext context) {
    final fraccion = barra.maximo <= 0 ? 0.0 : (barra.valor / barra.maximo).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  barra.etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              if (barra.detalle != null)
                Text(barra.detalle!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraccion,
              minHeight: 6,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation(primaryColorApp),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonaAvance extends StatelessWidget {
  final double avance;
  const _DonaAvance({required this.avance});

  @override
  Widget build(BuildContext context) {
    final v = avance.clamp(0, 100).toDouble();
    return SizedBox(
      width: 56,
      height: 56,
      child: CustomPaint(
        painter: _DonaPainter(v / 100),
        child: Center(
          child: Text(
            '${v.round()}%',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _DonaPainter extends CustomPainter {
  final double fraccion;
  _DonaPainter(this.fraccion);

  @override
  void paint(Canvas canvas, Size size) {
    const grosor = 6.0;
    final rect = Rect.fromLTWH(grosor / 2, grosor / 2, size.width - grosor, size.height - grosor);
    final fondo = Paint()
      ..color = const Color(0xFFF1F5F9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor;
    final arco = Paint()
      ..color = primaryColorApp
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, fondo);
    if (fraccion > 0) canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * fraccion, false, arco);
  }

  @override
  bool shouldRepaint(_DonaPainter old) => old.fraccion != fraccion;
}
