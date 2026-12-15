import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/src/presentation/views/recepcion/filtros_devolucion/filtros_devolucion.dart';

/// Menú "⋮" de las listas de devoluciones: orden y filtros combinables.
class OrdenDevolucionesMenu extends StatelessWidget {
  final FiltrosDevolucion filtros;
  final ValueChanged<FiltrosDevolucion> onCambiado;
  final VoidCallback onFiltrarPropietario;

  /// Las listas sin dato de backorder ocultan esa sección.
  final bool mostrarBackorder;

  const OrdenDevolucionesMenu({
    super.key,
    required this.filtros,
    required this.onCambiado,
    required this.onFiltrarPropietario,
    this.mostrarBackorder = true,
  });

  static const _valorPropietario = -1;
  static const _valorSoloMias = -2;
  static const _valorLimpiarFiltros = -3;

  static const _opciones = <(String, OrdenDevolucion, bool, String, IconData)>[
    (
      'PRIORIDAD',
      OrdenDevolucion.prioridad,
      false,
      'Alta primero',
      Icons.warning,
    ),
    ('', OrdenDevolucion.prioridad, true, 'Normal primero', Icons.low_priority),
    (
      'FECHA',
      OrdenDevolucion.fecha,
      false,
      'Más recientes',
      Icons.arrow_downward,
    ),
    ('', OrdenDevolucion.fecha, true, 'Más antiguos', Icons.arrow_upward),
    ('NOMBRE', OrdenDevolucion.nombre, true, 'A → Z', Icons.sort_by_alpha),
    ('', OrdenDevolucion.nombre, false, 'Z → A', Icons.sort_by_alpha),
    (
      'BACKORDER',
      OrdenDevolucion.backorder,
      false,
      'Con backorder primero',
      Icons.file_copy,
    ),
    (
      '',
      OrdenDevolucion.backorder,
      true,
      'Sin backorder primero',
      Icons.file_copy_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      tooltip: 'Filtros y ordenamiento',
      color: white,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.more_vert, color: white),
          if (filtros.activo)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: const Color(0xFF00E676),
                  shape: BoxShape.circle,
                  border: Border.all(color: primaryColorApp, width: 1.5),
                ),
              ),
            ),
        ],
      ),
      onSelected: (i) {
        switch (i) {
          case _valorLimpiarFiltros:
            onCambiado(FiltrosDevolucion.ninguno);
          case _valorSoloMias:
            onCambiado(filtros.alternarSoloMias());
          case _valorPropietario:
            onFiltrarPropietario();
          default:
            final opcion = _opciones[i];
            onCambiado(filtros.alternarOrden(opcion.$2, opcion.$3));
        }
      },
      itemBuilder: (_) {
        final items = <PopupMenuEntry<int>>[];
        for (var i = 0; i < _opciones.length; i++) {
          final (seccion, criterio, ascendente, texto, icono) = _opciones[i];
          if (criterio == OrdenDevolucion.backorder && !mostrarBackorder) {
            continue;
          }
          if (seccion.isNotEmpty) {
            if (items.isNotEmpty) items.add(const PopupMenuDivider());
            items.add(_titulo(seccion));
          }
          items.add(
            _opcion(
              valor: i,
              texto: texto,
              icono: icono,
              activo: filtros.orden(criterio) == ascendente,
            ),
          );
        }

        final propietario = filtros.propietario;
        items
          ..add(const PopupMenuDivider())
          ..add(_titulo('RESPONSABLE'))
          ..add(
            _opcion(
              valor: _valorSoloMias,
              texto: 'Mis devoluciones',
              icono: Icons.person_outline,
              activo: filtros.soloMias,
            ),
          )
          ..add(const PopupMenuDivider())
          ..add(_titulo('PROPIETARIO'))
          ..add(
            _opcion(
              valor: _valorPropietario,
              texto: propietario ?? 'Filtrar propietario',
              icono: Icons.person_search_outlined,
              activo: propietario != null,
              colorActivo: Colors.amber,
            ),
          );

        if (filtros.activo) {
          items
            ..add(const PopupMenuDivider())
            ..add(
              _opcion(
                valor: _valorLimpiarFiltros,
                texto: 'Limpiar filtros',
                icono: Icons.filter_alt_off_outlined,
                activo: true,
                colorActivo: Colors.redAccent,
                mostrarCheck: false,
              ),
            );
        }
        return items;
      },
    );
  }

  PopupMenuItem<int> _opcion({
    required int valor,
    required String texto,
    required IconData icono,
    required bool activo,
    Color? colorActivo,
    bool mostrarCheck = true,
  }) {
    final color = colorActivo ?? primaryColorApp;
    return PopupMenuItem<int>(
      value: valor,
      height: 40,
      child: Row(
        children: [
          Icon(icono, size: 16, color: activo ? color : Colors.grey),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: activo ? FontWeight.bold : FontWeight.normal,
                color: activo ? color : black,
              ),
            ),
          ),
          if (activo && mostrarCheck) Icon(Icons.check, size: 15, color: color),
        ],
      ),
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
