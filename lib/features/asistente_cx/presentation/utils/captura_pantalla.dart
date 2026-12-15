import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:get/get.dart';
import 'package:wms_app/core/utils/registro_errores_app.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/captura_adjunta.dart';

/// Pantalla de la app tomada en un momento: la imagen (sin comprimir, en la
/// GPU) y el nombre de la ruta. Se comprime a JPEG solo si se adjunta.
class PantallaTomada {
  final ui.Image imagen;
  final String ruta;
  final List<({DateTime hora, String mensaje})> errores;
  PantallaTomada(this.imagen, this.ruta, this.errores);

  /// Zona elegida por el usuario, en píxeles de [imagen]. null = completa.
  final recorte = ValueNotifier<Rect?>(null);

  void liberar() {
    recorte.dispose();
    imagen.dispose();
  }
}

/// Captura las pantallas de la app (lo que está dentro del `RepaintBoundary`
/// con [clave], que envuelve el navigator). La burbuja del asistente queda
/// fuera; el panel del chat no, por eso se captura antes de abrirlo.
class CapturaPantalla {
  CapturaPantalla._();

  static final clave = GlobalKey(debugLabel: 'captura_pantalla_app');

  /// Ancho máximo: legible para el modelo y liviano (~1.000 tokens).
  static const anchoMax = 720.0;
  static const calidadJpeg = 60;

  static Future<PantallaTomada?> tomar() async {
    try {
      final ctx = clave.currentContext;
      final ro = ctx?.findRenderObject();
      if (ctx == null || ro is! RenderRepaintBoundary || !ro.hasSize || ro.size.width <= 0) return null;
      final ratio = math.min(View.of(ctx).devicePixelRatio, anchoMax / ro.size.width);
      final imagen = await ro.toImage(pixelRatio: ratio);
      return PantallaTomada(imagen, Get.currentRoute, RegistroErroresApp.recientes);
    } catch (_) {
      return null;
    }
  }

  /// JPEG de la pantalla y su contexto. null si no se pudo comprimir.
  static Future<CapturaAdjunta?> adjuntar(PantallaTomada p) async {
    try {
      final r = p.recorte.value;
      final imagen = r == null ? p.imagen : await recortar(p.imagen, r);
      final png = await imagen.toByteData(format: ui.ImageByteFormat.png);
      final ancho = imagen.width;
      final alto = imagen.height;
      if (r != null) imagen.dispose();
      if (png == null) return null;
      final jpeg = await FlutterImageCompress.compressWithList(
        png.buffer.asUint8List(),
        minWidth: ancho,
        minHeight: alto,
        quality: calidadJpeg,
        format: CompressFormat.jpeg,
      );
      return CapturaAdjunta(jpeg: Uint8List.fromList(jpeg), contexto: contextoTexto(p.ruta, p.errores));
    } catch (_) {
      return null;
    }
  }

  /// Copia de la zona [r] de [imagen] (el que llama la libera).
  static Future<ui.Image> recortar(ui.Image imagen, Rect r) {
    final grabador = ui.PictureRecorder();
    final ancho = r.width.round().clamp(1, imagen.width);
    final alto = r.height.round().clamp(1, imagen.height);
    Canvas(grabador).drawImageRect(
      imagen,
      r,
      Rect.fromLTWH(0, 0, ancho.toDouble(), alto.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final dibujo = grabador.endRecording();
    return dibujo.toImage(ancho, alto).whenComplete(dibujo.dispose);
  }

  /// Bloque de texto que acompaña la captura.
  static String contextoTexto(String ruta, List<({DateTime hora, String mensaje})> errores, {DateTime? ahora}) {
    final n = ahora ?? DateTime.now();
    String hora(DateTime h) => '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';
    final recientes = errores.where((e) => n.difference(e.hora) < const Duration(minutes: 30)).toList();
    final fecha = '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
    return [
      '[Contexto de la app]',
      'Fecha y hora del equipo: $fecha ${hora(n)}',
      'Pantalla: ${ruta.isEmpty ? 'desconocida' : ruta}',
      if (recientes.isEmpty)
        'Errores recientes: ninguno'
      else ...[
        'Errores recientes:',
        for (final e in recientes) '- ${hora(e.hora)} ${e.mensaje}',
      ],
    ].join('\n');
  }
}
