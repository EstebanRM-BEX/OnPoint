import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/item_detalle.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/item_detalle_tile.dart';

/// Lista de [items] que muestra los primeros [visibles] y un botón para
/// desplegarla completa (por ejemplo, los productos a reubicar).
class ListaItemsExpandible extends StatefulWidget {
  final List<ItemDetalle> items;
  final int visibles;

  /// Nombre de los elementos en plural para el botón ("productos").
  final String nombrePlural;

  const ListaItemsExpandible({
    super.key,
    required this.items,
    this.visibles = 3,
    this.nombrePlural = 'productos',
  });

  @override
  State<ListaItemsExpandible> createState() => _ListaItemsExpandibleState();
}

class _ListaItemsExpandibleState extends State<ListaItemsExpandible> {
  bool _abierta = false;

  @override
  Widget build(BuildContext context) {
    final total = widget.items.length;
    final sobran = total - widget.visibles;
    final mostrados = _abierta || sobran <= 0 ? widget.items : widget.items.take(widget.visibles);
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in mostrados) ItemDetalleTile(item: item),
          if (sobran > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: primaryColorApp,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => setState(() => _abierta = !_abierta),
                icon: Icon(_abierta ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20),
                label: Text(
                  _abierta ? 'Ver menos' : 'Ver los $total ${widget.nombrePlural}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
