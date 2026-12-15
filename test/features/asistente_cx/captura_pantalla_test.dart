import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/core/utils/registro_errores_app.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/captura_adjunta.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/presentation/bloc/asistente_cx_bloc.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/asistente_accesos.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/captura_pantalla.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/recortar_captura.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/visor_captura.dart';

void main() {
  tearDown(RegistroErroresApp.limpiar);

  test('el registro guarda los últimos 5 errores, recortados', () {
    for (var i = 0; i < 7; i++) {
      RegistroErroresApp.registrar('error $i');
    }
    RegistroErroresApp.registrar('   ');
    expect(RegistroErroresApp.recientes.map((e) => e.mensaje), ['error 2', 'error 3', 'error 4', 'error 5', 'error 6']);
    RegistroErroresApp.registrar('x' * 600);
    expect(RegistroErroresApp.recientes.last.mensaje.length, 501);
  });

  test('el contexto lleva la pantalla y solo los errores de los últimos 30 min', () {
    final ahora = DateTime(2026, 12, 9, 10, 0);
    final texto = CapturaPantalla.contextoTexto(
      '/scan-product',
      [
        (hora: DateTime(2026, 12, 9, 9, 0), mensaje: 'viejo'),
        (hora: DateTime(2026, 12, 9, 9, 50), mensaje: 'Producto no pertenece a la orden'),
      ],
      ahora: ahora,
    );
    expect(texto, contains('Fecha y hora del equipo: 2026-12-09 10:00'));
    expect(texto, contains('Pantalla: /scan-product'));
    expect(texto, contains('- 09:50 Producto no pertenece a la orden'));
    expect(texto, isNot(contains('viejo')));
    expect(CapturaPantalla.contextoTexto('', const [], ahora: ahora), contains('Errores recientes: ninguno'));
  });

  test('máximo 3 capturas por conversación', () {
    final con = MensajeAsistente(autor: AutorMensaje.usuario, texto: 'a', captura: Uint8List(1));
    expect(AsistenteCxState(mensajes: [con, con]).puedeAdjuntar, isTrue);
    expect(AsistenteCxState(mensajes: [con, con, con]).puedeAdjuntar, isFalse);
  });

  test('sin el asistente montado, preguntar por un error solo cierra el diálogo', () async {
    var cerrado = false;
    expect(AsistenteAccesos.instance.puedePreguntar, isFalse);
    await AsistenteAccesos.instance.preguntarPorError('falló', () => cerrado = true);
    expect(cerrado, isTrue);
  });

  testWidgets('el RepaintBoundary con la clave se puede capturar', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(key: CapturaPantalla.clave, child: const ColoredBox(color: Colors.red)),
    ));
    final p = await tester.runAsync(CapturaPantalla.tomar);
    expect(p, isNotNull);
    expect(p!.imagen.width, lessThanOrEqualTo(CapturaPantalla.anchoMax.toInt()));
    p.liberar();
  });

  test('CapturaAdjunta compara por tamaño y contexto', () {
    expect(
      CapturaAdjunta(jpeg: Uint8List(3), contexto: 'c'),
      CapturaAdjunta(jpeg: Uint8List(3), contexto: 'c'),
    );
  });

  testWidgets('el visor muestra la imagen y se cierra', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => mostrarVisorCaptura(context, const SizedBox(key: Key('img'), width: 10, height: 10)),
          child: const Text('ver'),
        ),
      ),
    ));
    await tester.tap(find.text('ver'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('img')), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.byType(VisorCaptura), findsNothing);
  });

  Future<ui.Image> imagen(int w, int h) async {
    final g = ui.PictureRecorder();
    Canvas(g).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = Colors.blue);
    final d = g.endRecording();
    final i = await d.toImage(w, h);
    d.dispose();
    return i;
  }

  testWidgets('recortar devuelve solo la zona elegida', (tester) async {
    await tester.runAsync(() async {
      final i = await imagen(400, 800);
      final r = await CapturaPantalla.recortar(i, const Rect.fromLTWH(100, 200, 150, 90));
      expect((r.width, r.height), (150, 90));
      r.dispose();
      i.dispose();
    });
  });

  testWidgets('arrastrar la esquina achica el recorte y "Usar recorte" lo devuelve', (tester) async {
    final i = (await tester.runAsync(() => imagen(400, 800)))!;
    Rect? devuelto;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => devuelto = await showDialog<Rect?>(
            context: context,
            builder: (_) => RecortarCaptura(imagen: i),
          ),
          child: const Text('abrir'),
        ),
      ),
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    // Esquina inferior derecha de la imagen dibujada (BoxFit.contain).
    final area = tester.getRect(find.byKey(const Key('recorte_area')));
    final escala = (area.width / 400) < (area.height / 800) ? area.width / 400 : area.height / 800;
    final abajoDer = Offset(area.left + (area.width + 400 * escala) / 2, area.top + (area.height + 800 * escala) / 2);
    await tester.dragFrom(abajoDer - const Offset(2, 2), Offset(-100 * escala, -400 * escala));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usar recorte'));
    await tester.pumpAndSettle();
    expect(devuelto, isNotNull);
    expect(devuelto!.left, 0);
    expect(devuelto!.width, lessThan(400));
    expect(devuelto!.height, lessThan(800));
    i.dispose();
  });
}
