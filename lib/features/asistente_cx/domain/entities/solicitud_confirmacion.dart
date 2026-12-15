import 'package:equatable/equatable.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/item_detalle.dart';

export 'package:wms_app/features/asistente_cx/domain/entities/item_detalle.dart';

/// Una línea de la tarjeta: [antes] tachado (si hay) y [valor] debajo.
class FilaConfirmacion extends Equatable {
  final String etiqueta;
  final String valor;
  final String? antes;
  const FilaConfirmacion(this.etiqueta, this.valor, {this.antes});

  @override
  List<Object?> get props => [etiqueta, valor, antes];
}

/// Botón de una confirmación con varias salidas (por ejemplo, "Confirmar y
/// crear backorder" o "Imprimir"). [principal] se pinta relleno.
class OpcionConfirmacion extends Equatable {
  final String id;
  final String etiqueta;
  final bool principal;
  const OpcionConfirmacion(this.id, this.etiqueta, {this.principal = true});

  @override
  List<Object?> get props => [id, etiqueta, principal];
}

/// Opción que tocó el usuario (la llena el bloc antes de responder `true`).
class EleccionConfirmacion {
  String? opcion;
}

/// Acción que el agente quiere hacer en Odoo. La app la muestra al usuario
/// con Confirmar / Cancelar y solo la ejecuta si él la confirma.
class SolicitudConfirmacion extends Equatable {
  final String titulo;
  final String? subtitulo;
  final List<FilaConfirmacion> filas;

  /// Lista debajo de las filas, con su título (por ejemplo, "Productos (3)").
  final String? tituloItems;
  final List<ItemDetalle> items;

  /// Si no está vacía, la tarjeta muestra estos botones (uno debajo del otro)
  /// y Cancelar, en vez de Confirmar / Cancelar. La elegida queda en [eleccion].
  final List<OpcionConfirmacion> opciones;

  /// Aviso destacado (por ejemplo, cantidades menores a las pedidas).
  final String? aviso;

  final EleccionConfirmacion eleccion;

  /// Texto del botón que no ejecuta nada ("Cancelar", "No").
  final String textoCancelar;

  SolicitudConfirmacion({
    this.textoCancelar = 'Cancelar',
    required this.titulo,
    this.subtitulo,
    required this.filas,
    this.tituloItems,
    this.items = const [],
    this.opciones = const [],
    this.aviso,
    EleccionConfirmacion? eleccion,
  }) : eleccion = eleccion ?? EleccionConfirmacion();

  @override
  List<Object?> get props => [titulo, subtitulo, filas, tituloItems, items, opciones, aviso, textoCancelar];
}

/// Pide al usuario que confirme [solicitud]. `true` = ejecutar.
typedef ConfirmarAccion = Future<bool> Function(SolicitudConfirmacion solicitud);
