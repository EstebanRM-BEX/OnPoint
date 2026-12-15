import 'package:flutter/material.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/abrir_info_rapida.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/resultado_seccion_titulo.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';
import 'package:wms_app/features/info_rapida/presentation/utils/info_rapida_format.dart';
import 'package:wms_app/features/info_rapida/presentation/widgets/cards/location_card.dart';
import 'package:wms_app/features/info_rapida/presentation/widgets/cards/product_detail_card.dart';

/// Producto consultado por el agente, con las mismas tarjetas de
/// Información Rápida (solo lectura). Transferir o ver la imagen se hace
/// en la pantalla real.
class ResultadoProductoCard extends StatefulWidget {
  final ProductoInfo producto;
  const ResultadoProductoCard({super.key, required this.producto});

  /// Ubicaciones que se muestran en el chat; el resto, en Información Rápida.
  static const int maxUbicaciones = 5;

  @override
  State<ResultadoProductoCard> createState() => _ResultadoProductoCardState();
}

class _ResultadoProductoCardState extends State<ResultadoProductoCard> {
  static String _num(double? v) => v == null ? '' : formatCantidad(v);

  late final ProductoInfo p = widget.producto;
  late final _nombre = TextEditingController(text: p.nombre);
  late final _referencia = TextEditingController(text: p.referencia);
  late final _precio = TextEditingController(text: _num(p.precio));
  late final _peso = TextEditingController(text: _num(p.peso));
  late final _volumen = TextEditingController(text: _num(p.volumen));
  late final _barcode = TextEditingController(text: p.codigoBarras);
  bool _expandido = false;

  @override
  void dispose() {
    for (final c in [_nombre, _referencia, _precio, _peso, _volumen, _barcode]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ubicaciones = p.ubicaciones;
    final visibles = ubicaciones.take(ResultadoProductoCard.maxUbicaciones).toList();
    void abrir() => abrirEnInfoRapida(context, p);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProductDetailCard(
          product: p,
          isEditMode: false,
          isExpanded: _expandido,
          nameController: _nombre,
          referenceController: _referencia,
          priceController: _precio,
          pesoController: _peso,
          volumenController: _volumen,
          barcodeController: _barcode,
          onViewImage: abrir,
          onToggleExpanded: () => setState(() => _expandido = !_expandido),
          onSubmitUpdate: () {},
        ),
        ResultadoSeccionTitulo(titulo: 'Ubicaciones', total: ubicaciones.length),
        for (final u in visibles)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LocationCard(ubicacion: u, onTransfer: abrir),
          ),
        AbrirInfoRapidaButton(
          info: p,
          texto: ubicaciones.length > visibles.length
              ? 'Ver las ${ubicaciones.length} ubicaciones en Información Rápida'
              : 'Abrir en Información Rápida',
        ),
      ],
    );
  }
}
