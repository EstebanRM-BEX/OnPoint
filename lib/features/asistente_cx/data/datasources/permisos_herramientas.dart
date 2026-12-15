import 'package:wms_app/features/user/domain/entities/user_configuration.dart';

/// Qué herramientas del asistente puede usar el usuario según su perfil de
/// `/api/configurations`. Mismas reglas que la app: los módulos se abren por
/// rol (admin entra a todo), editar producto pide `updateItemInventory` y
/// editar ubicación `updateLocationInventory` (cualquier rol, como Info Rápida).
///
/// Se usa dos veces: para no mandarle a Claude las herramientas que el
/// usuario no puede usar, y para revalidar con el perfil fresco antes de
/// cada acción que modifica Odoo.
class PermisosHerramientas {
  const PermisosHerramientas._();

  static const transferencia = {
    'transferencia_estado',
    'transferencia_ubicacion',
    'transferencia_agregar',
    'transferencia_quitar',
    'transferencia_cargar_origen',
    'transferencia_crear',
    'transferencia_descartar',
  };

  /// Las usan el inventario y la transferencia.
  static const conteoYTransferencia = {'codigo_conteo', 'lotes_de_producto'};

  /// Modifican Odoo: se revalidan con el perfil recién pedido.
  static const acciones = {
    'actualizar_producto',
    'actualizar_ubicacion',
    'registrar_conteo',
    'transferencia_crear',
    'terminar_recepcion',
    'terminar_expedicion',
    'validar_expedicion',
  };

  static const controladas = {
    ...transferencia,
    ...conteoYTransferencia,
    'registrar_conteo',
    'actualizar_producto',
    'actualizar_ubicacion',
    'terminar_recepcion',
  };

  static bool _rol(UserProfile p, String rol) => p.rol == rol || p.rol == 'admin';

  /// null si puede usarla; si no, el motivo para el agente.
  static String? bloqueo(String herramienta, UserProfile p) {
    final inventario = _rol(p, 'inventory');
    final transfer = _rol(p, 'transfer');
    if (herramienta == 'actualizar_producto' && !(p.updateItemInventory ?? false)) {
      return 'El usuario no tiene el permiso "Editar producto". Se habilita en el WMS.';
    }
    if (herramienta == 'actualizar_ubicacion' && !(p.updateLocationInventory ?? false)) {
      return 'El usuario no tiene el permiso "Editar ubicación". Se habilita en el WMS.';
    }
    if (herramienta == 'terminar_recepcion') {
      if (!_rol(p, 'reception')) {
        return 'El usuario no tiene acceso al módulo de recepción (su rol es ${p.rol ?? 'sin rol'}). Se habilita en el WMS.';
      }
      if (p.hideValidateReception ?? false) {
        return 'El usuario no tiene habilitado terminar recepciones (en la app no ve el botón "Terminar recepción"). Se habilita en el WMS.';
      }
    }
    if (herramienta == 'registrar_conteo' && !inventario) {
      return 'El usuario no tiene acceso al módulo de inventario (su rol es ${p.rol ?? 'sin rol'}). Se habilita en el WMS.';
    }
    if (transferencia.contains(herramienta) && !transfer) {
      return 'El usuario no tiene acceso al módulo de transferencias (su rol es ${p.rol ?? 'sin rol'}). Se habilita en el WMS.';
    }
    if (conteoYTransferencia.contains(herramienta) && !inventario && !transfer) {
      return 'El usuario no tiene acceso a inventario ni a transferencias. Se habilita en el WMS.';
    }
    return null;
  }

  /// Herramientas que no se le mandan a Claude, ordenadas para que la lista
  /// sea siempre igual y la caché del prompt se aproveche.
  static List<String> ocultas(UserProfile p) =>
      [for (final h in controladas) if (bloqueo(h, p) != null) h]..sort();
}
