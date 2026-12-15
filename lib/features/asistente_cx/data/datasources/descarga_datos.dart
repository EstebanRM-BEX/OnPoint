import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';

class ErrorDescarga implements Exception {
  final String mensaje;
  ErrorDescarga(this.mensaje);
  @override
  String toString() => mensaje;
}

/// Qué se descarga y la tarjeta para confirmarlo.
class DescargaDatos {
  static const tipos = {
    'productos': 'productos',
    'ubicaciones': 'ubicaciones',
    'novedades': 'novedades',
    'terceros': 'terceros',
    'tipos_empaque': 'tipos de empaque',
  };

  final String que;
  final bool completa;
  const DescargaDatos._(this.que, this.completa);

  static DescargaDatos? de(String que, {bool completa = false}) =>
      tipos.containsKey(que) ? DescargaDatos._(que, completa) : null;

  String get nombre => tipos[que]!;

  /// Productos y ubicaciones traen solo los cambios o todo.
  bool get conModo => que == 'productos' || que == 'ubicaciones';

  SolicitudConfirmacion solicitud() => SolicitudConfirmacion(
        titulo: 'Descargar $nombre',
        subtitulo: 'Del WMS a este equipo',
        filas: [
          FilaConfirmacion('Datos', nombre[0].toUpperCase() + nombre.substring(1)),
          if (conModo) FilaConfirmacion('Modo', completa ? 'Completa (todo)' : 'Solo cambios'),
        ],
        aviso: conModo && completa
            ? 'La descarga completa puede tardar varios minutos. No cierres la app mientras termina.'
            : conModo
                ? 'Trae solo lo que cambió desde la última descarga.'
                : null,
        opciones: const [OpcionConfirmacion('descargar', 'Descargar')],
      );
}
