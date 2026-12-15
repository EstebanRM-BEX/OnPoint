import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wms_app/features/asistente_cx/data/config/asistente_config.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/asistente_remote_data_source.dart';
import 'package:wms_app/features/asistente_cx/data/repositories/asistente_cx_repository_impl.dart';
import 'dart:typed_data';

import 'package:wms_app/features/asistente_cx/domain/entities/captura_adjunta.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/voto_respuesta.dart';

/// Proxy simulado: devuelve las respuestas en orden y guarda lo que recibió.
class _RemotoFalso implements AsistenteRemoteDataSource {
  final List<Object> respuestas; // SalidaTurno o AsistenteException
  final enviados = <List<Map<String, dynamic>>>[];
  final turnos = <String>[];
  final conversaciones = <String>[];
  _RemotoFalso(this.respuestas);

  final ocultasEnviadas = <List<String>>[];

  @override
  void olvidarPerfil() {}

  @override
  Future<SalidaTurno> chat(
    List<Map<String, dynamic>> messages, {
    String conversacionId = '',
    String turnoId = '',
    List<String> herramientasOcultas = const [],
  }) async {
    ocultasEnviadas.add(herramientasOcultas);
    enviados.add((jsonDecode(jsonEncode(messages)) as List).cast<Map<String, dynamic>>());
    turnos.add(turnoId);
    conversaciones.add(conversacionId);
    final r = respuestas.removeAt(0);
    if (r is AsistenteException) throw r;
    return r as SalidaTurno;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _ToolsFalsas implements AgenteToolsExecutor {
  final llamadas = <String>[];
  List<String> ocultas = const [];

  @override
  Future<List<String>> herramientasOcultas() async => ocultas;

  @override
  Future<ResultadoHerramienta> ejecutar(LlamadaHerramienta l, {ConfirmarAccion? confirmar, void Function(String)? onEstado}) async {
    llamadas.add(l.nombre);
    return ResultadoHerramienta({'total_novedades': 2, 'args': l.args});
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

SalidaTurno _texto(String t) => SalidaTurno(contenido: [
      {'type': 'text', 'text': t},
    ], stopReason: 'end_turn');

SalidaTurno _tool(String id, {String nombre = 'listar_novedades'}) => SalidaTurno(contenido: [
      {'type': 'thinking', 'thinking': '', 'signature': 'firma-$id'},
      {'type': 'tool_use', 'id': id, 'name': nombre, 'input': <String, dynamic>{}},
    ], stopReason: 'tool_use');

void main() {
  test('ejecuta la herramienta y devuelve el thinking sin cambios', () async {
    final remoto = _RemotoFalso([_tool('tu_1'), _texto('Hay 2 novedades.')]);
    final tools = _ToolsFalsas();
    final repo = AsistenteCxRepositoryImpl(remoto, tools);

    final r = await repo.enviar('cuántas novedades hay');

    expect(r.texto, 'Hay 2 novedades.');
    expect(r.herramientas, ['listar_novedades']);
    expect(tools.llamadas, ['listar_novedades']);
    final segunda = remoto.enviados[1];
    expect(segunda, hasLength(3));
    expect(segunda[0], {'role': 'user', 'content': 'cuántas novedades hay'});
    expect(segunda[1]['content'][0], {'type': 'thinking', 'thinking': '', 'signature': 'firma-tu_1'});
    final resultado = segunda[2]['content'][0] as Map;
    expect(resultado['type'], 'tool_result');
    expect(resultado['tool_use_id'], 'tu_1');
    expect(jsonDecode(resultado['content'] as String)['total_novedades'], 2);
    expect(repo.historial, hasLength(4));
  });

  test('con captura manda imagen, pregunta y contexto; el recorte corta en esa pregunta', () async {
    final remoto = _RemotoFalso([_texto('Toca Reintentar.')]);
    final repo = AsistenteCxRepositoryImpl(remoto, _ToolsFalsas());
    await repo.enviar(
      'qué hago',
      captura: CapturaAdjunta(jpeg: Uint8List.fromList([1, 2, 3]), contexto: '[Contexto de la app]\nPantalla: /picking'),
    );
    final c = remoto.enviados[0][0]['content'] as List;
    expect(c[0], {
      'type': 'image',
      'source': {'type': 'base64', 'media_type': 'image/jpeg', 'data': base64Encode([1, 2, 3])},
    });
    expect(c[1], {'type': 'text', 'text': 'qué hago'});
    expect(c[2]['text'], contains('Pantalla: /picking'));
  });

  test('manda las herramientas ocultas por permisos en todas las vueltas', () async {
    final remoto = _RemotoFalso([_tool('a'), _texto('listo')]);
    final tools = _ToolsFalsas()..ocultas = ['actualizar_producto', 'transferencia_crear'];
    await AsistenteCxRepositoryImpl(remoto, tools).enviar('hola');
    expect(remoto.ocultasEnviadas, [
      ['actualizar_producto', 'transferencia_crear'],
      ['actualizar_producto', 'transferencia_crear'],
    ]);
  });

  test('las vueltas de una pregunta comparten turno; reiniciar cambia la conversación', () async {
    final remoto = _RemotoFalso([_tool('tu_1'), _texto('a'), _texto('b'), _texto('c')]);
    final repo = AsistenteCxRepositoryImpl(remoto, _ToolsFalsas());
    await repo.enviar('uno');
    await repo.enviar('dos');
    expect(remoto.turnos[0], remoto.turnos[1]);
    expect(remoto.turnos[2], isNot(remoto.turnos[0]));
    expect(remoto.conversaciones.toSet(), hasLength(1));
    repo.reiniciar();
    await repo.enviar('tres');
    expect(remoto.conversaciones.last, isNot(remoto.conversaciones.first));
  });

  group('token del asistente', () {
    late List<http.Request> pedidos;
    late int sesiones;
    late String Function(http.Request) respuestaChat;

    AsistenteRemoteDataSource ds({String sessionId = 'sess-123', DateTime Function()? ahora}) {
      return AsistenteRemoteDataSource(
        client: MockClient((req) async {
          pedidos.add(req);
          if (req.url.path == '/v1/sesion') {
            sesiones++;
            final b = jsonDecode(req.body) as Map<String, dynamic>;
            if (b['session_id'] != 'sess-123') {
              return http.Response(jsonEncode({'error': 'x', 'codigo': 'sesion_odoo'}), 401);
            }
            return http.Response(jsonEncode({
              'token': 'tok-$sesiones',
              'expira': DateTime.now().add(const Duration(hours: 12)).toIso8601String(),
            }), 200);
          }
          final status = respuestaChat(req);
          if (status == '401') return http.Response(jsonEncode({'error': 'vencido', 'codigo': 'token'}), 401);
          return http.Response(jsonEncode({'content': [{'type': 'text', 'text': 'ok'}], 'stop_reason': 'end_turn'}), 200);
        }),
        deviceId: () async => 'pda-1',
        perfil: () async => {'modelo_pda': 'CT58'},
        sesionOdoo: () async => SesionOdooApp(cliente: 'https://odoo.x.co', sessionId: sessionId),
        ahora: ahora,
      );
    }

    setUp(() {
      pedidos = [];
      sesiones = 0;
      respuestaChat = (_) => '200';
    });

    const msgs = [
      {'role': 'user', 'content': 'hola'},
    ];

    test('pide el token una vez y lo reusa', () async {
      final d = ds();
      await d.chat(msgs, conversacionId: 'c1', turnoId: 't1');
      await d.chat(msgs);
      expect(sesiones, 1);
      final sesion = jsonDecode(pedidos.first.body);
      expect(sesion, {'cliente': 'https://odoo.x.co', 'session_id': 'sess-123'});
      final chats = pedidos.where((p) => p.url.path == '/v1/chat').toList();
      expect(chats.map((p) => p.headers['Authorization']), ['Bearer tok-1', 'Bearer tok-1']);
      expect(jsonDecode(chats.first.body)['contexto'], {'modelo_pda': 'CT58', 'conversacion_id': 'c1', 'turno_id': 't1'});
      expect(jsonDecode(chats.first.body).containsKey('herramientas_ocultas'), isFalse);
    }, skip: !AsistenteConfig.habilitado ? 'Correr con --dart-define ASISTENTE_URL y ASISTENTE_APP_KEY' : false);

    test('manda herramientas_ocultas cuando hay', () async {
      await ds().chat(msgs, herramientasOcultas: ['transferencia_crear']);
      final chat = pedidos.firstWhere((p) => p.url.path == '/v1/chat');
      expect(jsonDecode(chat.body)['herramientas_ocultas'], ['transferencia_crear']);
    }, skip: !AsistenteConfig.habilitado ? 'Correr con --dart-define ASISTENTE_URL y ASISTENTE_APP_KEY' : false);

    test('si el proxy dice que el token venció, pide otro y reintenta', () async {
      var primera = true;
      respuestaChat = (_) {
        if (primera) {
          primera = false;
          return '401';
        }
        return '200';
      };
      final s = await ds().chat(msgs);
      expect(s.textos, ['ok']);
      expect(sesiones, 2);
      expect(pedidos.last.headers['Authorization'], 'Bearer tok-2');
    }, skip: !AsistenteConfig.habilitado ? 'Correr con --dart-define ASISTENTE_URL y ASISTENTE_APP_KEY' : false);

    test('renueva el token cuando está por vencer', () async {
      var ahora = DateTime.now();
      final d = ds(ahora: () => ahora);
      await d.chat(msgs);
      ahora = ahora.add(const Duration(hours: 11, minutes: 56));
      await d.chat(msgs);
      expect(sesiones, 2);
    }, skip: !AsistenteConfig.habilitado ? 'Correr con --dart-define ASISTENTE_URL y ASISTENTE_APP_KEY' : false);

    test('feedback: manda el voto con el token; el comentario solo en dislike', () async {
      final d = ds();
      await d.feedback('t1', VotoRespuesta.like, motivo: MotivoDislike.otro, comentario: 'x');
      await d.feedback('t2', VotoRespuesta.dislike, motivo: MotivoDislike.noEntendio, comentario: '  era R01  ');
      final votos = pedidos.where((p) => p.url.path == '/v1/feedback').toList();
      expect(votos.map((p) => p.headers['Authorization']), ['Bearer tok-1', 'Bearer tok-1']);
      expect(jsonDecode(votos[0].body), {'turno_id': 't1', 'voto': 'like'});
      expect(jsonDecode(votos[1].body),
          {'turno_id': 't2', 'voto': 'dislike', 'motivo': 'no_entendio', 'comentario': 'era R01'});
    }, skip: !AsistenteConfig.habilitado ? 'Correr con --dart-define ASISTENTE_URL y ASISTENTE_APP_KEY' : false);

    test('feedback de un turno que el proxy no conoce: error', () async {
      final d = AsistenteRemoteDataSource(
        client: MockClient((req) async => req.url.path == '/v1/sesion'
            ? http.Response(jsonEncode({'token': 't', 'expira': DateTime.now().add(const Duration(hours: 1)).toIso8601String()}), 200)
            : http.Response(jsonEncode({'error': 'No existe ese mensaje'}), 404)),
        deviceId: () async => 'pda-1',
        perfil: () async => const {},
        sesionOdoo: () async => const SesionOdooApp(cliente: 'https://odoo.x.co', sessionId: 's'),
      );
      await expectLater(d.feedback('zz', VotoRespuesta.like), throwsA(isA<AsistenteException>()));
    }, skip: !AsistenteConfig.habilitado ? 'Correr con --dart-define ASISTENTE_URL y ASISTENTE_APP_KEY' : false);

    test('sesión de Odoo vencida: mensaje para volver a iniciar sesión', () async {
      await expectLater(
        ds(sessionId: 'vieja').chat(msgs),
        throwsA(predicate((e) => '$e'.contains('Vuelve a iniciar sesión'))),
      );
      expect(pedidos.where((p) => p.url.path == '/v1/chat'), isEmpty);
    }, skip: !AsistenteConfig.habilitado ? 'Correr con --dart-define ASISTENTE_URL y ASISTENTE_APP_KEY' : false);
  });

  test('si falla sin haber ejecutado herramientas, el turno se borra', () async {
    final remoto = _RemotoFalso([
      _texto('Hola'),
      const AsistenteException('Sin conexión con el asistente.'),
      _texto('Listo'),
    ]);
    final repo = AsistenteCxRepositoryImpl(remoto, _ToolsFalsas());
    await repo.enviar('hola');
    await expectLater(repo.enviar('otra'), throwsA(isA<AsistenteException>()));
    expect(repo.historial, hasLength(2));
    await repo.enviar('de nuevo');
    expect(remoto.enviados.last.map((m) => m['role']), ['user', 'assistant', 'user']);
  });

  test('si falla después de ejecutar herramientas, el historial sigue válido', () async {
    final remoto = _RemotoFalso([
      _tool('tu_1', nombre: 'registrar_conteo'),
      const AsistenteException('El asistente tardó demasiado.'),
      _texto('ok'),
    ]);
    final repo = AsistenteCxRepositoryImpl(remoto, _ToolsFalsas());
    await expectLater(repo.enviar('registra 5'), throwsA(isA<AsistenteException>()));
    // El conteo pudo quedar registrado: se conserva y se cierra el turno.
    expect(repo.historial.map((m) => m['role']), ['user', 'assistant', 'user', 'assistant']);
    await repo.enviar('siguiente');
    expect(remoto.enviados.last.last, {'role': 'user', 'content': 'siguiente'});
  });

  test('error que pide reiniciar borra la conversación', () async {
    final remoto = _RemotoFalso([
      _texto('Hola'),
      const AsistenteException('No se pudo procesar.', reiniciar: true),
    ]);
    final repo = AsistenteCxRepositoryImpl(remoto, _ToolsFalsas());
    await repo.enviar('hola');
    await expectLater(
      repo.enviar('otra'),
      throwsA(predicate((e) => '$e'.contains('conversación nueva'))),
    );
    expect(repo.historial, isEmpty);
  });

  test('al pasar el tope de vueltas responde las herramientas pendientes', () async {
    final remoto = _RemotoFalso([
      for (var i = 0; i < 7; i++) _tool('tu_$i'),
      _texto('Listo'),
    ]);
    final repo = AsistenteCxRepositoryImpl(remoto, _ToolsFalsas());
    await repo.enviar('bucle');
    final ultimo = repo.historial.last;
    expect(ultimo['role'], 'user');
    expect((ultimo['content'] as List).single['is_error'], true);

    // La siguiente pregunta va en el mismo mensaje del usuario.
    await repo.enviar('y ahora');
    final enviado = remoto.enviados.last.last['content'] as List;
    expect(enviado.first['type'], 'tool_result');
    expect(enviado.last, {'type': 'text', 'text': 'y ahora'});
  });

  test('una negativa del modelo no deja el turno en el historial', () async {
    final remoto = _RemotoFalso([
      const SalidaTurno(contenido: [], stopReason: 'refusal'),
    ]);
    final repo = AsistenteCxRepositoryImpl(remoto, _ToolsFalsas());
    final r = await repo.enviar('algo raro');
    expect(r.texto, contains('No puedo ayudarte'));
    expect(repo.historial, isEmpty);
  });

  test('parsear: 429 con motivo da un aviso claro de tope; 400 pide reiniciar', () {
    expect(
      () => AsistenteRemoteDataSource.parsear(429, '{"error":"Límite de hoy","motivo":"diario"}'),
      throwsA(predicate((e) => e is AsistenteException && e.tope == 'diario' && e.mensaje.contains('toda la empresa') && !e.reiniciar)),
    );
    expect(
      () => AsistenteRemoteDataSource.parsear(429, '{"error":"x","motivo":"capturas"}'),
      throwsA(predicate((e) => e is AsistenteException && e.tope == 'capturas' && e.mensaje.contains('sin imagen'))),
    );
    expect(
      () => AsistenteRemoteDataSource.parsear(429, '{"error":"x","motivo":"conversacion"}'),
      throwsA(predicate((e) => e is AsistenteException && e.tope == 'conversacion' && e.reiniciar)),
    );
    expect(
      () => AsistenteRemoteDataSource.parsear(429, '{"error":"Espera"}'),
      throwsA(predicate((e) => e is AsistenteException && e.tope == null && e.mensaje == 'Espera')),
    );
    expect(
      () => AsistenteRemoteDataSource.parsear(400, '{"error":"x"}'),
      throwsA(predicate((e) => e is AsistenteException && e.reiniciar)),
    );
    final s = AsistenteRemoteDataSource.parsear(200, jsonEncode({
      'content': [
        {'type': 'text', 'text': ' hola '},
        {'type': 'tool_use', 'id': 't', 'name': 'buscar_producto', 'input': {'texto': 'avicur'}},
      ],
      'stop_reason': 'tool_use',
    }));
    expect(s.textos, ['hola']);
    expect(s.llamadas.single.args, {'texto': 'avicur'});
  });

  test('idSeguro limpia el device id', () {
    expect(AsistenteRemoteDataSource.idSeguro('02:AB:cd'), '02:AB:cd');
    expect(AsistenteRemoteDataSource.idSeguro('a b/c'), 'a_b_c');
    expect(AsistenteRemoteDataSource.idSeguro(''), 'sin-id');
  });
}
