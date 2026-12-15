import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/packing_pedido/presentation/bloc/list/packing_pedido_list_bloc.dart';

/// Menú "⋮" de la lista: orden y filtros combinables por responsable, propietario y criterios.
class OrdenPedidosPackMenu extends StatelessWidget {
  final bool? ordenSecuencia;
  final bool? ordenPrioridad;
  final bool? ordenFecha;
  final bool? ordenNombre;
  final bool? ordenBackorder;
  final String? propietario;
  final bool soloMios;
  final bool tieneFiltroActivo;
  final void Function(OrdenPedidosPack orden, bool ascendente) onOrden;
  final VoidCallback onFiltrarPropietario;
  final VoidCallback onSoloMios;
  final VoidCallback onLimpiarFiltros;

  const OrdenPedidosPackMenu({
    super.key,
    this.ordenSecuencia,
    this.ordenPrioridad,
    this.ordenFecha,
    this.ordenNombre,
    this.ordenBackorder,
    required this.propietario,
    required this.soloMios,
    this.tieneFiltroActivo = true,
    required this.onOrden,
    required this.onFiltrarPropietario,
    required this.onSoloMios,
    required this.onLimpiarFiltros,
  });

  static const _valorPropietario = -1;
  static const _valorSoloMios = -2;
  static const _valorLimpiarFiltros = -3;

  static const _opciones = <(String, OrdenPedidosPack, bool, String, IconData)>[
    (
      'PRIORIDAD',
      OrdenPedidosPack.prioridad,
      false,
      'Alta primero',
      Icons.warning,
    ),
    (
      '',
      OrdenPedidosPack.prioridad,
      true,
      'Normal primero',
      Icons.low_priority,
    ),
    (
      'FECHA',
      OrdenPedidosPack.fecha,
      false,
      'Más recientes',
      Icons.arrow_downward,
    ),
    ('', OrdenPedidosPack.fecha, true, 'Más antiguos', Icons.arrow_upward),
    ('NOMBRE', OrdenPedidosPack.nombre, true, 'A → Z', Icons.sort_by_alpha),
    ('', OrdenPedidosPack.nombre, false, 'Z → A', Icons.sort_by_alpha),
    (
      'BACKORDER',
      OrdenPedidosPack.backorder,
      false,
      'Con backorder primero',
      Icons.file_copy,
    ),
    (
      '',
      OrdenPedidosPack.backorder,
      true,
      'Sin backorder primero',
      Icons.file_copy_outlined,
    ),
    (
      'SECUENCIA WMS',
      OrdenPedidosPack.secuencia,
      true,
      'Menor secuencia primero',
      Icons.format_list_numbered,
    ),
    (
      '',
      OrdenPedidosPack.secuencia,
      false,
      'Mayor secuencia primero',
      Icons.format_list_numbered_rtl,
    ),
  ];

  bool _isOpcionActiva(OrdenPedidosPack ord, bool asc) {
    return switch (ord) {
      OrdenPedidosPack.secuencia => ordenSecuencia == asc,
      OrdenPedidosPack.prioridad => ordenPrioridad == asc,
      OrdenPedidosPack.fecha => ordenFecha == asc,
      OrdenPedidosPack.nombre => ordenNombre == asc,
      OrdenPedidosPack.backorder => ordenBackorder == asc,
    };
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      tooltip: 'Filtros y ordenamiento',
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.more_vert, color: white),
          if (tieneFiltroActivo)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: const Color(0xFF00E676),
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
      onSelected: (i) {
        if (i == _valorLimpiarFiltros) return onLimpiarFiltros();
        if (i == _valorSoloMios) return onSoloMios();
        if (i == _valorPropietario) return onFiltrarPropietario();
        final o = _opciones[i];
        onOrden(o.$2, o.$3);
      },
      itemBuilder: (_) {
        final items = <PopupMenuEntry<int>>[];
        for (var i = 0; i < _opciones.length; i++) {
          final (seccion, ord, asc, texto, icono) = _opciones[i];
          if (seccion.isNotEmpty) {
            if (items.isNotEmpty) items.add(const PopupMenuDivider());
            items.add(_titulo(seccion));
          }
          final activo = _isOpcionActiva(ord, asc);
          items.add(
            PopupMenuItem<int>(
              value: i,
              height: 40,
              child: Row(
                children: [
                  Icon(
                    icono,
                    size: 16,
                    color: activo ? primaryColorApp : Colors.grey,
                  ),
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
            ),
          );
        }
        items
          ..add(const PopupMenuDivider())
          ..add(_titulo('RESPONSABLE'))
          ..add(
            PopupMenuItem<int>(
              value: _valorSoloMios,
              height: 40,
              child: Row(
                children: [
                  Icon(
                    Icons.person_outline,
                    size: 16,
                    color: soloMios ? primaryColorApp : Colors.grey,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Mis pedidos',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: soloMios
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: soloMios ? primaryColorApp : black,
                    ),
                  ),
                  if (soloMios) ...[
                    const Spacer(),
                    Icon(Icons.check, size: 15, color: primaryColorApp),
                  ],
                ],
              ),
            ),
          )
          ..add(const PopupMenuDivider())
          ..add(_titulo('PROPIETARIO'))
          ..add(
            PopupMenuItem<int>(
              value: _valorPropietario,
              height: 40,
              child: Row(
                children: [
                  Icon(
                    Icons.person_search_outlined,
                    size: 16,
                    color: propietario != null ? Colors.amber : Colors.grey,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      propietario ?? 'Filtrar propietario',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: propietario != null ? Colors.amber : black,
                        fontWeight: propietario != null
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        if (tieneFiltroActivo) {
          items
            ..add(const PopupMenuDivider())
            ..add(
              const PopupMenuItem<int>(
                value: _valorLimpiarFiltros,
                height: 40,
                child: Row(
                  children: [
                    Icon(
                      Icons.filter_alt_off_outlined,
                      size: 16,
                      color: Colors.redAccent,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Limpiar filtros',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.redAccent,
                      ),
                    ),
                  ],
                ),
              ),
            );
        }
        return items;
      },
    );
  }

  PopupMenuItem<int> _titulo(String texto) => PopupMenuItem<int>(
    enabled: false,
    height: 30,
    child: Text(
      texto,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 12,
        color: Colors.grey,
      ),
    ),
  );
}
