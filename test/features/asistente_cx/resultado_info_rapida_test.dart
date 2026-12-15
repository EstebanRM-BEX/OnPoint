import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/mensaje_asistente_bubble.dart';
import 'package:wms_app/features/info_rapida/data/models/info_rapida_remote_model.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

Map<String, dynamic> _producto(int i) => {
      'id': 4800 + i,
      'producto': 'Producto $i',
      'cantidad': 10.0 + i,
      'reservado': 1.0,
      'cantidad_mano': 11.0 + i,
      'codigo_barras': '77000$i',
      'lote': 'L-$i',
      'unidad_medida': 'Unidades',
    };

void main() {
  testWidgets('una ubicación consultada se muestra con sus productos y el acceso a Info Rápida', (tester) async {
    final ubicacion = InfoRapidaRemoteModel.fromResultMap({
      'code': 200,
      'type': 'ubicacion',
      'result': {
        'id': 18,
        'nombre': 'R01N01P22',
        'nombre_completo': 'M0/Existencias/R01N01P22',
        'codigo_barras': 'R01N01P22',
        'tipo_ubicacion': 'internal',
        'ubicacion_padre': 'Existencias',
        'productos': [for (var i = 0; i < 7; i++) _producto(i)],
      },
    });

    await tester.pumpWidget(_app(MensajeAsistenteBubble(
      mensaje: MensajeAsistente(
        autor: AutorMensaje.agente,
        texto: 'La ubicación R01N01P22 tiene 7 productos.',
        resultados: [ubicacion],
      ),
    )));

    expect(find.text('UBICACIÓN FÍSICA'), findsOneWidget);
    expect(find.textContaining('Producto 0'), findsWidgets);
    // Solo 5 en el chat; el resto se ve en Información Rápida.
    expect(find.textContaining('Producto 6'), findsNothing);
    expect(find.text('Ver los 7 productos en Información Rápida'), findsOneWidget);
  });
}
