import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wms_app/core/services/websocket_service.dart';
import 'package:wms_app/core/utils/prefs/pref_keys.dart';

/// Servidor WebSocket local que anota conexiones y suscripciones.
class _Servidor {
  late final HttpServer _http;
  final List<WebSocket> sockets = [];
  final List<int> lastPedidos = [];
  int cerrados = 0;

  String get url => 'ws://127.0.0.1:${_http.port}';

  Future<void> abrir() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      sockets.add(socket);
      socket.listen((data) {
        final msg = jsonDecode(data as String) as Map<String, dynamic>;
        lastPedidos.add(msg['data']['last'] as int);
      }, onDone: () => cerrados++);
    });
  }

  Future<void> cerrar() => _http.close(force: true);
}

Future<void> _hasta(bool Function() condicion) async {
  final limite = DateTime.now().add(const Duration(seconds: 3));
  while (!condicion()) {
    if (DateTime.now().isAfter(limite)) fail('La condición no se cumplió');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Future<void> _esperar(int ms) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late _Servidor servidor;
  late WebSocketService service;

  void ciclo(List<AppLifecycleState> estados) {
    for (final estado in estados) {
      binding.handleAppLifecycleStateChanged(estado);
    }
  }

  void aSegundoPlano() => ciclo([
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]);

  void aPrimerPlano() => ciclo([
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);

  setUp(() async {
    // El binding de pruebas bloquea la red real.
    HttpOverrides.global = null;
    servidor = _Servidor();
    await servidor.abrir();
    SharedPreferences.setMockInitialValues({
      PrefKeys.isLoggedIn: true,
      PrefKeys.enterprise: servidor.url,
      PrefKeys.cookie: 'session_id=abc; Path=/',
    });
    service = WebSocketService()
      ..backgroundGrace = const Duration(milliseconds: 100);
    await service.connect();
    await _hasta(() => servidor.lastPedidos.length == 1);
  });

  tearDown(() async {
    service.dispose();
    await servidor.cerrar();
    // Deja el binding en primer plano para el siguiente caso.
    if (binding.lifecycleState == AppLifecycleState.paused) aPrimerPlano();
  });

  test('en segundo plano cierra y al volver pide desde la última id', () async {
    final recibido = service.messages.first;
    servidor.sockets.single.add(
      jsonEncode([
        {
          'id': 7,
          'message': {'type': 'otro'},
        },
      ]),
    );
    await recibido;

    aSegundoPlano();
    await _hasta(() => servidor.cerrados == 1);
    // Ni reconecta solo ni acepta connect() mientras sigue atrás.
    await service.connect();
    await _esperar(1300);
    expect(servidor.sockets, hasLength(1));

    aPrimerPlano();
    await _hasta(() => servidor.lastPedidos.length == 2);
    expect(servidor.lastPedidos, [0, 7]);
  });

  test('una pausa corta (cámara, diálogo) no corta la conexión', () async {
    aSegundoPlano();
    aPrimerPlano();
    await _esperar(250);

    expect(servidor.sockets, hasLength(1));
    expect(servidor.cerrados, 0);
  });

  test('si se cerró la sesión estando atrás, al volver no conecta', () async {
    aSegundoPlano();
    await _hasta(() => servidor.cerrados == 1);
    service.disconnect();

    aPrimerPlano();
    await _esperar(250);

    expect(servidor.sockets, hasLength(1));
  });
}
