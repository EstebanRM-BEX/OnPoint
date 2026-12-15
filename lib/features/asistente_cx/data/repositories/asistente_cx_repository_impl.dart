import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/captura_adjunta.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/ficha_resumen.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/informe_operacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/permisos_usuario.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/producto_encontrado.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';

import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/asistente_remote_data_source.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/domain/repositories/asistente_cx_repository.dart';

/// Conversación con Claude a través del proxy. La API no guarda estado: la
/// app lleva el historial y lo manda completo en cada vuelta. Las respuestas
/// del modelo se guardan tal cual (con su thinking) porque la API exige
/// recibirlas sin cambios junto con los resultados de las herramientas.
class AsistenteCxRepositoryImpl implements AsistenteCxRepository {
  final AsistenteRemoteDataSource _remoto;
  final AgenteToolsExecutor _tools;

  /// Vueltas máximas agente → app → agente en un mismo turno.
  static const int _maxVueltas = 6;

  /// Topes del historial que se manda (el proxy acepta 80 mensajes y 512 KB).
  static const int _maxMensajes = 60;
  static const int _maxCaracteres = 300000;

  final List<Map<String, dynamic>> _historial = [];
  String _conversacionId = _nuevoId();

  AsistenteCxRepositoryImpl(this._remoto, this._tools);

  @visibleForTesting
  List<Map<String, dynamic>> get historial => List.unmodifiable(_historial);

  @override
  void reiniciar() {
    _historial.clear();
    _conversacionId = _nuevoId();
    _remoto.olvidarPerfil();
  }

  static String _nuevoId() {
    final r = Random.secure();
    return List.generate(12, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  }

  @override
  Future<RespuestaAgente> enviar(
    String texto, {
    void Function(String estado)? onEstado,
    ConfirmarAccion? confirmar,
    CapturaAdjunta? captura,
  }) async {
    final textos = <String>[];
    final usadas = <String>[];
    final resultados = <InfoRapida>[];
    final encontrados = <ProductoEncontrado>[];
    final opciones = <OpcionElegible>[];
    final fichas = <FichaResumen>[];
    final permisos = <PermisosUsuario>[];
    final informes = <InformeOperacion>[];

    final inicio = _historial.length;
    final turnoId = _nuevoId();
    var toolsEjecutadas = false;
    _agregarUsuario(texto, captura);
    onEstado?.call('Pensando…');

    try {
      // Una vez por pregunta: igual en todas las vueltas (caché del prompt).
      final ocultas = await _tools.herramientasOcultas();
      for (var vuelta = 0;; vuelta++) {
        _recortar();
        final salida = await _remoto.chat(
          _historial,
          conversacionId: _conversacionId,
          turnoId: turnoId,
          herramientasOcultas: ocultas,
        );
        final incompleta = salida.stopReason == 'refusal' || salida.stopReason == 'max_tokens';

        if (incompleta) {
          // Sin herramientas a medias: solo el texto, para que el historial
          // siga siendo válido en la próxima pregunta.
          final aviso = salida.stopReason == 'refusal'
              ? 'No puedo ayudarte con eso. Pregúntame sobre la bodega o el inventario.'
              : 'La respuesta quedó incompleta. Intenta pedirlo de forma más corta.';
          if (!toolsEjecutadas) {
            _historial.removeRange(inicio, _historial.length);
          } else {
            _historial.add({
              'role': 'assistant',
              'content': [
                {'type': 'text', 'text': salida.textos.isEmpty ? aviso : salida.textos.join('\n\n')},
              ],
            });
          }
          textos.addAll(salida.textos.isEmpty ? [aviso] : salida.textos);
          break;
        }

        _historial.add({'role': 'assistant', 'content': salida.contenido});
        textos.addAll(salida.textos);
        final llamadas = salida.llamadas;
        if (llamadas.isEmpty) break;

        if (vuelta >= _maxVueltas) {
          // Se responden igual para no dejar herramientas sin resultado.
          _historial.add({
            'role': 'user',
            'content': [
              for (final l in llamadas)
                {
                  'type': 'tool_result',
                  'tool_use_id': l.id,
                  'content': 'No se ejecutó: se alcanzó el límite de pasos de este turno.',
                  'is_error': true,
                },
            ],
          });
          break;
        }

        onEstado?.call(_estadoDe(llamadas.first.nombre));
        final bloques = <Map<String, dynamic>>[];
        // En orden: las que piden confirmación no deben abrir dos tarjetas a la vez.
        for (final l in llamadas) {
          usadas.add(l.nombre);
          final r = await _tools.ejecutar(l, confirmar: confirmar, onEstado: onEstado);
          if (r.info != null) resultados.add(r.info!);
          encontrados.addAll(r.encontrados);
          opciones.addAll(r.opciones);
          if (r.ficha != null) fichas.add(r.ficha!);
          if (r.permisos != null) permisos.add(r.permisos!);
          if (r.informe != null) informes.add(r.informe!);
          bloques.add({
            'type': 'tool_result',
            'tool_use_id': l.id,
            'content': jsonEncode(r.respuesta),
            if (r.respuesta.containsKey('error')) 'is_error': true,
          });
        }
        toolsEjecutadas = true;
        _historial.add({'role': 'user', 'content': bloques});
        onEstado?.call('Preparando la respuesta…');
      }
    } on AsistenteException catch (e) {
      if (e.reiniciar) {
        _historial.clear();
        _conversacionId = _nuevoId();
        throw AsistenteException('${e.mensaje} Empecé una conversación nueva.', tope: e.tope);
      }
      _deshacer(inicio, toolsEjecutadas);
      rethrow;
    } catch (_) {
      _deshacer(inicio, toolsEjecutadas);
      rethrow;
    }

    return RespuestaAgente(
      texto: textos.isEmpty ? '(El agente no respondió texto)' : textos.join('\n\n'),
      herramientas: usadas,
      resultados: resultados,
      encontrados: busquedaResuelta(encontrados, resultados) ? const [] : encontrados,
      opciones: opciones,
      fichas: fichas,
      permisos: permisos,
      informes: informes,
      turnoId: turnoId,
    );
  }

  @override
  Future<void> calificar(String turnoId, VotoRespuesta voto, {MotivoDislike? motivo, String? comentario}) =>
      _remoto.feedback(turnoId, voto, motivo: motivo, comentario: comentario);

  /// La lista de una búsqueda sobra si el agente ya consultó uno de esos
  /// productos: la ficha completa aparece debajo.
  @visibleForTesting
  static bool busquedaResuelta(List<ProductoEncontrado> encontrados, List<InfoRapida> resultados) {
    final ids = {for (final r in resultados) if (r is ProductoInfo) r.id};
    return encontrados.any((p) => ids.contains(p.id));
  }

  /// Agrega el texto del usuario. Si el último mensaje ya es del usuario
  /// (resultados de herramientas de un turno cortado), va en ese mismo
  /// mensaje: la API exige alternar usuario y asistente.
  /// Con [captura]: imagen, la pregunta y el contexto de la app (la pregunta
  /// va antes del contexto para que el proxy la guarde como pregunta).
  void _agregarUsuario(String texto, [CapturaAdjunta? captura]) {
    final bloques = <Map<String, dynamic>>[
      if (captura != null)
        {
          'type': 'image',
          'source': {'type': 'base64', 'media_type': 'image/jpeg', 'data': base64Encode(captura.jpeg)},
        },
      {'type': 'text', 'text': texto},
      if (captura != null) {'type': 'text', 'text': captura.contexto},
    ];
    if (_historial.isNotEmpty && _historial.last['role'] == 'user') {
      final c = _historial.last['content'];
      _historial.last['content'] = [
        if (c is String) {'type': 'text', 'text': c} else ...(c as List),
        ...bloques,
      ];
      return;
    }
    _historial.add({'role': 'user', 'content': captura == null ? texto : bloques});
  }

  /// Pregunta del usuario (no resultado de herramientas): ahí se puede cortar.
  static bool _esPregunta(Map<String, dynamic> m) {
    if (m['role'] != 'user') return false;
    final c = m['content'];
    return c is String || (c is List && !c.any((b) => b is Map && b['type'] == 'tool_result'));
  }

  /// Falló la llamada. Si ya se ejecutaron herramientas (un conteo pudo
  /// quedar registrado) se conserva lo hecho y se cierra el turno para que el
  /// historial siga siendo válido; si no, se borra el turno completo.
  void _deshacer(int inicio, bool toolsEjecutadas) {
    if (!toolsEjecutadas) {
      if (_historial.length > inicio) _historial.removeRange(inicio, _historial.length);
      return;
    }
    if (_historial.isNotEmpty && _historial.last['role'] == 'user') {
      _historial.add({
        'role': 'assistant',
        'content': [
          {'type': 'text', 'text': '(Se perdió la conexión antes de responder.)'},
        ],
      });
    }
  }

  /// Quita los turnos más viejos si el historial pasa los topes. Solo corta
  /// donde empieza una pregunta escrita, para no separar una herramienta de
  /// su resultado.
  void _recortar() {
    int tamano() => jsonEncode(_historial).length;
    while (_historial.length > _maxMensajes || tamano() > _maxCaracteres) {
      final corte = _historial.indexWhere(_esPregunta, 1);
      if (corte <= 0) return;
      _historial.removeRange(0, corte);
    }
  }

  static String _estadoDe(String herramienta) => switch (herramienta) {
        'consultar_por_codigo_barras' => 'Buscando el código en el WMS…',
        'consultar_por_id' => 'Consultando en el WMS…',
        'stock_de_producto' => 'Revisando existencias…',
        'listar_ubicaciones' => 'Consultando ubicaciones…',
        'listar_novedades' => 'Consultando novedades…',
        'mis_bodegas' => 'Consultando tus bodegas…',
        'mis_permisos' => 'Consultando tus permisos…',
        'info_dispositivo' => 'Revisando el equipo…',
        'consultar_documento' => 'Buscando el documento…',
        'pedidos_de_cliente' => 'Buscando los pedidos del cliente…',
        'documentos_asignados' => 'Revisando los documentos asignados…',
        'abrir_documento' => 'Abriendo la pantalla…',
        'descargar_datos' => 'Preparando la descarga…',
        'elegir_opcion' => 'Preparando las opciones…',
        'terminar_expedicion' => 'Revisando la expedición…',
        'validar_expedicion' => 'Revisando la expedición…',
        'expediciones' => 'Buscando expediciones…',
        'buscar_documentos' => 'Buscando documentos…',
        'informe_documentos' => 'Armando el informe…',
        'terminar_recepcion' => 'Revisando la recepción…',
        'ubicacion_mas_cercana' => 'Buscando la ubicación más cercana…',
        'listar_tipos_empaque' => 'Consultando tipos de empaque…',
        'buscar_producto' => 'Buscando productos…',
        'actualizar_producto' => 'Revisando el producto…',
        'actualizar_ubicacion' => 'Revisando la ubicación…',
        'lotes_de_producto' => 'Consultando lotes…',
        'codigo_conteo' => 'Buscando el código…',
        'registrar_conteo' => 'Validando el conteo…',
        _ => 'Consultando en el WMS…',
      };
}
