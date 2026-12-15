import 'package:flutter/material.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/abrir_info_rapida.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/resultado_producto_card.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/resultado_ubicacion_card.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';

/// Muestra un resultado de Información Rápida según su tipo.
class ResultadoInfoRapida extends StatelessWidget {
  final InfoRapida info;
  const ResultadoInfoRapida({super.key, required this.info});

  @override
  Widget build(BuildContext context) => switch (info) {
        ProductoInfo p => ResultadoProductoCard(producto: p),
        UbicacionInfo u => ResultadoUbicacionCard(ubicacion: u),
        PaqueteInfo pq => AbrirInfoRapidaButton(info: pq, texto: 'Ver el paquete en Información Rápida'),
      };
}
