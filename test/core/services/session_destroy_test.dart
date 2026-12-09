import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/src/api/api_request_service.dart';

class _RealHttp extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // flutter_secure_storage en memoria (la cookie vive ahí).
  final almacen = <String, String>{};
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        final key = (call.arguments as Map)['key'] as String?;
        switch (call.method) {
          case 'read':
            return almacen[key];
          case 'write':
            almacen[key!] = (call.arguments as Map)['value'] as String;
            return null;
          case 'delete':
            almacen.remove(key);
            return null;
        }
        return null;
      },
    );
  });
  setUp(almacen.clear);

  test('destroySession hace POST a /web/session/destroy con {params:{}} y session_id',
      () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    String? path, cookie, body, method;
    server.listen((req) async {
      path = req.uri.path;
      method = req.method;
      cookie = req.headers.value('cookie');
      body = await utf8.decoder.bind(req).join();
      req.response
        ..statusCode = 200
        ..write('{"jsonrpc":"2.0","result":null}');
      await req.response.close();
    });

    SharedPreferences.setMockInitialValues({
      'enterprise': 'http://127.0.0.1:${server.port}',
      'cookie': 'session_id=abc123; Path=/; HttpOnly',
    });

    final ok = await HttpOverrides.runWithHttpOverrides(
      () => ApiRequestService().destroySession(),
      _RealHttp(),
    );
    await server.close(force: true);

    expect(ok, isTrue);
    expect(method, 'POST');
    expect(path, '/web/session/destroy');
    expect(cookie, 'session_id=abc123');
    expect(jsonDecode(body!), {'params': {}});
  });

  test('destroySession no lanza si no hay servidor ni cookie', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await ApiRequestService().destroySession(), isFalse);

    SharedPreferences.setMockInitialValues({
      'enterprise': 'http://127.0.0.1:1',
      'cookie': 'session_id=x',
    });
    expect(await ApiRequestService().destroySession(), isFalse);
    expect(await PrefUtils.getEnterprise(), isNotEmpty);
  });
}
