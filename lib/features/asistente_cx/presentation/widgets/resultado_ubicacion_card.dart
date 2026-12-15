import 'package:flutter/material.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/abrir_info_rapida.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/resultado_seccion_titulo.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';
import 'package:wms_app/features/info_rapida/presentation/widgets/cards/location_detail_card.dart';
import 'package:wms_app/features/info_rapida/presentation/widgets/cards/mass_transfer_product_card.dart';

/// Ubicación consultada por el agente, con las mismas tarjetas de
/// Información Rápida (solo lectura).
class ResultadoUbicacionCard extends StatefulWidget {
  final UbicacionInfo ubicacion;
  const ResultadoUbicacionCard({super.key, required this.ubicacion});

  /// Productos que se muestran en el chat; el resto, en Información Rápida.
  static const int maxProductos = 5;

  @override
  State<ResultadoUbicacionCard> createState() => _ResultadoUbicacionCardState();
}

class _ResultadoUbicacionCardState extends State<ResultadoUbicacionCard> {
  late final _nombre = TextEditingController(text: widget.ubicacion.nombre);
  late final _barcode = TextEditingController(text: widget.ubicacion.codigoBarras);

  @override
  void dispose() {
    _nombre.dispose();
    _barcode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.ubicacion;
    final productos = u.productos;
    final visibles = productos.take(ResultadoUbicacionCard.maxProductos).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LocationDetailCard(
          ubicacion: u,
          isEditMode: false,
          nameController: _nombre,
          barcodeController: _barcode,
          onSubmitUpdate: () {},
        ),
        ResultadoSeccionTitulo(titulo: 'Productos', total: productos.length),
        for (final p in visibles)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: MassTransferProductCard(
              producto: p,
              massTransferActive: false,
              isSelected: false,
              onToggleSelected: (_) {},
              onOpenDetail: () => abrirEnInfoRapida(context, u),
            ),
          ),
        AbrirInfoRapidaButton(
          info: u,
          texto: productos.length > visibles.length
              ? 'Ver los ${productos.length} productos en Información Rápida'
              : 'Abrir en Información Rápida',
        ),
      ],
    );
  }
}
