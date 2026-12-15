import 'package:wms_app/src/presentation/views/recepcion/filtros_devolucion/filtros_devolucion.dart';
import 'package:wms_app/src/presentation/views/recepcion/models/recepcion_response_batch_model.dart';
import 'package:wms_app/src/presentation/views/recepcion/models/recepcion_response_model.dart';

// Odoo manda `false` en campos vacíos.
String _texto(dynamic valor) =>
    valor == null || valor is bool ? '' : valor.toString();

DatosDevolucion datosDeDevolucion(ResultEntrada d) {
  final backorderId = d.backorderId;
  return DatosDevolucion(
    nombre: _texto(d.name),
    propietario: _texto(d.propietario),
    prioridad: _texto(d.priority),
    fecha: DateTime.tryParse(_texto(d.fechaCreacion)),
    responsableId: d.responsableId ?? 0,
    tieneBackorder:
        (backorderId is num && backorderId != 0) ||
        _texto(d.backorderName).isNotEmpty,
    escaneables: [
      _texto(d.purchaseOrderName),
      _texto(d.origin),
      _texto(d.numeroEntrada),
    ],
    buscables: [_texto(d.proveedor), _texto(d.backorderName)],
  );
}

/// Las devoluciones por batch no traen backorder.
DatosDevolucion datosDeDevolucionBatch(ReceptionBatch d) => DatosDevolucion(
  nombre: _texto(d.name),
  propietario: _texto(d.propietario),
  prioridad: _texto(d.priority),
  fecha: DateTime.tryParse(_texto(d.fechaCreacion)),
  responsableId: d.responsableId ?? 0,
  escaneables: [_texto(d.purchaseOrderName), _texto(d.zonaEntrega)],
  buscables: [_texto(d.proveedor)],
);
