import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/ficha_resumen.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/informe_operacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/permisos_usuario.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/producto_encontrado.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/voto_respuesta.dart';

export 'package:wms_app/features/asistente_cx/domain/entities/voto_respuesta.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';

enum AutorMensaje { usuario, agente, sistema }

class MensajeAsistente extends Equatable {
  final AutorMensaje autor;
  final String texto;

  /// Herramientas que la app ejecutó para responder (solo mensajes del agente).
  final List<String> herramientas;

  /// Productos o ubicaciones consultados, para mostrarlos como en
  /// Información Rápida.
  final List<InfoRapida> resultados;

  /// Productos que encontró una búsqueda por nombre.
  final List<ProductoEncontrado> encontrados;

  /// Opciones para tocar (por ejemplo, los lotes de un producto).
  final List<OpcionElegible> opciones;

  /// Fichas cortas (inventario rápido).
  final List<FichaResumen> fichas;

  /// Permisos del usuario (mismas tarjetas de la pantalla de permisos).
  final List<PermisosUsuario> permisos;

  /// Informes con gráficas de documentos de operación.
  final List<InformeOperacion> informes;

  /// Turno del proxy al que corresponde la respuesta (para calificarla).
  final String? turnoId;

  /// Calificación que dio el usuario, si ya votó.
  final VotoRespuesta? voto;

  /// Captura de pantalla que mandó el usuario con su pregunta (JPEG).
  final Uint8List? captura;

  /// Mensaje del sistema por un tope de uso (se muestra como aviso, no error).
  final bool limite;

  const MensajeAsistente({
    this.limite = false,
    required this.autor,
    required this.texto,
    this.herramientas = const [],
    this.resultados = const [],
    this.encontrados = const [],
    this.opciones = const [],
    this.fichas = const [],
    this.permisos = const [],
    this.informes = const [],
    this.turnoId,
    this.voto,
    this.captura,
  });

  MensajeAsistente conVoto(VotoRespuesta? voto) => MensajeAsistente(
        autor: autor,
        texto: texto,
        herramientas: herramientas,
        resultados: resultados,
        encontrados: encontrados,
        opciones: opciones,
        fichas: fichas,
        permisos: permisos,
        informes: informes,
        turnoId: turnoId,
        voto: voto,
        captura: captura,
        limite: limite,
      );

  @override
  List<Object?> get props => [autor, texto, herramientas, resultados, encontrados, opciones, fichas, permisos, informes, turnoId, voto, captura?.length, limite];
}

class RespuestaAgente extends Equatable {
  final String texto;
  final List<String> herramientas;
  final List<InfoRapida> resultados;
  final List<ProductoEncontrado> encontrados;
  final List<OpcionElegible> opciones;
  final List<FichaResumen> fichas;
  final List<PermisosUsuario> permisos;
  final List<InformeOperacion> informes;
  final String? turnoId;

  const RespuestaAgente({
    required this.texto,
    this.herramientas = const [],
    this.resultados = const [],
    this.encontrados = const [],
    this.opciones = const [],
    this.fichas = const [],
    this.permisos = const [],
    this.informes = const [],
    this.turnoId,
  });

  @override
  List<Object?> get props => [texto, herramientas, resultados, encontrados, opciones, fichas, permisos, informes, turnoId];
}
