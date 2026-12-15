import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';

/// Menú de orden y filtros combinables (secuencia WMS, fecha, nombre, cliente, propietario)
/// usado en el header de [ListExpeditionScreen].
class ExpedicionSortMenuWidget extends StatelessWidget {
  final bool? ordenSecuencia;
  final bool? ordenFecha;
  final bool? ordenNombre;
  final bool? ordenCliente;
  final String? selectedPropietario;
  final bool tieneFiltroActivo;
  final void Function(String field, bool ascending) onSort;
  final VoidCallback onFilterPropietario;
  final VoidCallback onClearFilters;

  const ExpedicionSortMenuWidget({
    super.key,
    this.ordenSecuencia,
    this.ordenFecha,
    this.ordenNombre,
    this.ordenCliente,
    this.selectedPropietario,
    this.tieneFiltroActivo = false,
    required this.onSort,
    required this.onFilterPropietario,
    required this.onClearFilters,
  });

  bool _isOptionActive(String key) {
    return switch (key) {
      'secuencia_asc' => ordenSecuencia == true,
      'secuencia_desc' => ordenSecuencia == false,
      'fecha_desc' => ordenFecha == false,
      'fecha_asc' => ordenFecha == true,
      'nombre_asc' => ordenNombre == true,
      'nombre_desc' => ordenNombre == false,
      'cliente_asc' => ordenCliente == true,
      'cliente_desc' => ordenCliente == false,
      _ => false,
    };
  }

  TextStyle _menuStyle(String key) {
    final active = _isOptionActive(key);
    return TextStyle(
      fontSize: 13,
      color: active ? primaryColorApp : black,
      fontWeight: active ? FontWeight.bold : FontWeight.normal,
    );
  }

  Color _iconColor(String key) {
    return _isOptionActive(key) ? primaryColorApp : Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.more_vert, color: Colors.white),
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
      onSelected: (value) {
        if (value == 'clear_filters') {
          onClearFilters();
          return;
        }
        if (value == 'filter_propietario') {
          onFilterPropietario();
          return;
        }
        switch (value) {
          case 'secuencia_asc':
            onSort('secuencia', true);
            break;
          case 'secuencia_desc':
            onSort('secuencia', false);
            break;
          case 'fecha_desc':
            onSort('fecha', false);
            break;
          case 'fecha_asc':
            onSort('fecha', true);
            break;
          case 'nombre_asc':
            onSort('nombre', true);
            break;
          case 'nombre_desc':
            onSort('nombre', false);
            break;
          case 'cliente_asc':
            onSort('cliente', true);
            break;
          case 'cliente_desc':
            onSort('cliente', false);
            break;
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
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
        PopupMenuItem(
          value: 'secuencia_asc',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.format_list_numbered,
                size: 16,
                color: _iconColor('secuencia_asc'),
              ),
              const SizedBox(width: 8),
              Text(
                'Menor secuencia primero',
                style: _menuStyle('secuencia_asc'),
              ),
              if (_isOptionActive('secuencia_asc')) ...[
                const Spacer(),
                const Icon(Icons.check, size: 15, color: primaryColorApp),
              ],
            ],
          ),
        ),
        PopupMenuItem(
          value: 'secuencia_desc',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.format_list_numbered_rtl,
                size: 16,
                color: _iconColor('secuencia_desc'),
              ),
              const SizedBox(width: 8),
              Text(
                'Mayor secuencia primero',
                style: _menuStyle('secuencia_desc'),
              ),
              if (_isOptionActive('secuencia_desc')) ...[
                const Spacer(),
                const Icon(Icons.check, size: 15, color: primaryColorApp),
              ],
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          enabled: false,
          height: 30,
          child: Text(
            'FECHA',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ),
        PopupMenuItem(
          value: 'fecha_desc',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: 16,
                color: _iconColor('fecha_desc'),
              ),
              const SizedBox(width: 8),
              Text(
                'Más reciente primero',
                style: _menuStyle('fecha_desc'),
              ),
              if (_isOptionActive('fecha_desc')) ...[
                const Spacer(),
                const Icon(Icons.check, size: 15, color: primaryColorApp),
              ],
            ],
          ),
        ),
        PopupMenuItem(
          value: 'fecha_asc',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: 16,
                color: _iconColor('fecha_asc'),
              ),
              const SizedBox(width: 8),
              Text(
                'Más antiguo primero',
                style: _menuStyle('fecha_asc'),
              ),
              if (_isOptionActive('fecha_asc')) ...[
                const Spacer(),
                const Icon(Icons.check, size: 15, color: primaryColorApp),
              ],
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          enabled: false,
          height: 30,
          child: Text(
            'CONSECUTIVO',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ),
        PopupMenuItem(
          value: 'nombre_asc',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.arrow_upward,
                size: 16,
                color: _iconColor('nombre_asc'),
              ),
              const SizedBox(width: 8),
              Text('Consecutivo (A-Z)', style: _menuStyle('nombre_asc')),
              if (_isOptionActive('nombre_asc')) ...[
                const Spacer(),
                const Icon(Icons.check, size: 15, color: primaryColorApp),
              ],
            ],
          ),
        ),
        PopupMenuItem(
          value: 'nombre_desc',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.arrow_downward,
                size: 16,
                color: _iconColor('nombre_desc'),
              ),
              const SizedBox(width: 8),
              Text('Consecutivo (Z-A)', style: _menuStyle('nombre_desc')),
              if (_isOptionActive('nombre_desc')) ...[
                const Spacer(),
                const Icon(Icons.check, size: 15, color: primaryColorApp),
              ],
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          enabled: false,
          height: 30,
          child: Text(
            'CLIENTE',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ),
        PopupMenuItem(
          value: 'cliente_asc',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.person_outline,
                size: 16,
                color: _iconColor('cliente_asc'),
              ),
              const SizedBox(width: 8),
              Text('Cliente (A-Z)', style: _menuStyle('cliente_asc')),
              if (_isOptionActive('cliente_asc')) ...[
                const Spacer(),
                const Icon(Icons.check, size: 15, color: primaryColorApp),
              ],
            ],
          ),
        ),
        PopupMenuItem(
          value: 'cliente_desc',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.person_outline,
                size: 16,
                color: _iconColor('cliente_desc'),
              ),
              const SizedBox(width: 8),
              Text('Cliente (Z-A)', style: _menuStyle('cliente_desc')),
              if (_isOptionActive('cliente_desc')) ...[
                const Spacer(),
                const Icon(Icons.check, size: 15, color: primaryColorApp),
              ],
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          enabled: false,
          height: 30,
          child: Text(
            'PROPIETARIO',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ),
        PopupMenuItem(
          value: 'filter_propietario',
          height: 40,
          child: Row(
            children: [
              Icon(
                Icons.person_search_outlined,
                size: 16,
                color: selectedPropietario != null
                    ? Colors.amber
                    : Colors.grey,
              ),
              const SizedBox(width: 8),
              Text(
                selectedPropietario ?? 'Todos',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selectedPropietario != null
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: selectedPropietario != null
                      ? Colors.amber[800]
                      : black,
                ),
              ),
              if (selectedPropietario != null) ...[
                const Spacer(),
                const Icon(
                  Icons.check,
                  size: 15,
                  color: Colors.amber,
                ),
              ],
            ],
          ),
        ),
        if (tieneFiltroActivo) ...[
          const PopupMenuDivider(),
          const PopupMenuItem<String>(
            value: 'clear_filters',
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
        ],
      ],
    );
  }
}
