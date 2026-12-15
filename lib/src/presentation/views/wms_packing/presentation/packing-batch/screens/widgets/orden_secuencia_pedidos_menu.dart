import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';

/// Menú "⋮" de la lista de pedidos del batch: orden por secuencia WMS.
class OrdenSecuenciaPedidosMenu extends StatelessWidget {
  final bool ascendente;
  final ValueChanged<bool> onOrden;
  final bool tieneFiltroActivo;

  const OrdenSecuenciaPedidosMenu({
    super.key,
    required this.ascendente,
    required this.onOrden,
    this.tieneFiltroActivo = true,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<bool>(
      tooltip: 'Filtro de secuencia WMS',
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.more_vert, color: white),
          if (tieneFiltroActivo)
            Positioned(
              top: 2,
              right: 2,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: const Color(0xFF00E676), // Verde brillante indicador de filtro activo
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primaryColorApp,
                    width: 1.5,
                  ),
                ),
              ),
            ),
        ],
      ),
      onSelected: onOrden,
      itemBuilder: (_) => [
        const PopupMenuItem<bool>(
          enabled: false,
          height: 30,
          child: Text(
            'SECUENCIA WMS',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ),
        _item(true, 'Menor secuencia primero', Icons.format_list_numbered),
        _item(false, 'Mayor secuencia primero', Icons.format_list_numbered_rtl),
      ],
    );
  }

  PopupMenuItem<bool> _item(bool valor, String texto, IconData icono) {
    final activo = valor == ascendente;
    return PopupMenuItem<bool>(
      value: valor,
      height: 40,
      child: Row(
        children: [
          Icon(icono, size: 16, color: activo ? primaryColorApp : Colors.grey),
          const SizedBox(width: 8),
          Text(
            texto,
            style: TextStyle(
              fontSize: 13,
              fontWeight: activo ? FontWeight.bold : FontWeight.normal,
              color: activo ? primaryColorApp : black,
            ),
          ),
          if (activo) ...[
            const Spacer(),
            Icon(Icons.check, size: 15, color: primaryColorApp),
          ],
        ],
      ),
    );
  }
}
