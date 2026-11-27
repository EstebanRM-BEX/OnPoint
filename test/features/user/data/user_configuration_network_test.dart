import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:wms_app/core/error/exceptions.dart';
import 'package:wms_app/core/error/failures.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/features/user/data/datasources/user_local_data_source.dart';
import 'package:wms_app/features/user/data/datasources/user_remote_data_source.dart';
import 'package:wms_app/features/user/data/models/user_configuration_model.dart';
import 'package:wms_app/features/user/data/repositories/user_repository_impl.dart';
import 'package:wms_app/src/api/api_request_service.dart';

class _Api extends Mock implements ApiRequestService {}

class _Remote extends Mock implements UserRemoteDataSource {}

class _Local extends Mock implements UserLocalDataSource {}

class _Red extends Mock implements NetworkInfo {}

/// Un corte de red al arrancar no debe confundirse con el 404 real de Odoo
/// multi-base (cookie inválida): antes ambos terminaban en "Tu sesión no es
/// válida" y el operario era expulsado a 'enterprice'.
void main() {
  group('ApiRequestService.isClientNetworkError', () {
    test('respuesta sintética 404/408 → true', () {
      expect(
        ApiRequestService.isClientNetworkError(
          ApiRequestService.buildClientErrorResponse(404, 'Error de red'),
        ),
        isTrue,
      );
      expect(
        ApiRequestService.isClientNetworkError(
          ApiRequestService.buildClientErrorResponse(408, 'Timeout'),
        ),
        isTrue,
      );
    });

    test('404 real del servidor (HTML o JSON de Odoo) → false', () {
      expect(
        ApiRequestService.isClientNetworkError(
          http.Response('<html>Not Found</html>', 404),
        ),
        isFalse,
      );
      expect(
        ApiRequestService.isClientNetworkError(
          http.Response('{"error":{"code":404,"data":{"name":"werkzeug"}}}', 404),
        ),
        isFalse,
      );
    });
  });

  group('UserRemoteDataSource.getUserConfiguration', () {
    late _Api api;
    late UserRemoteDataSourceImpl ds;

    setUp(() {
      api = _Api();
      ds = UserRemoteDataSourceImpl(api);
    });

    void responde(http.Response r) {
      when(() => api.get(
            endpoint: any(named: 'endpoint'),
            isunecodePath: any(named: 'isunecodePath'),
            isLoadinDialog: any(named: 'isLoadinDialog'),
          )).thenAnswer((_) async => r);
    }

    test('404 sintético (sin red) → NetworkException', () {
      responde(ApiRequestService.buildClientErrorResponse(404, 'Error de red'));
      expect(ds.getUserConfiguration(), throwsA(isA<NetworkException>()));
    });

    test('404 real de Odoo → ServerException de sesión inválida', () {
      responde(http.Response('<html>Not Found</html>', 404));
      expect(
        ds.getUserConfiguration(),
        throwsA(isA<ServerException>().having(
          (e) => e.message,
          'message',
          contains('sesión no es válida'),
        )),
      );
    });
  });

  group('UserRepositoryImpl.getUserConfiguration', () {
    late _Remote remote;
    late _Local local;
    late _Red red;
    late UserRepositoryImpl repo;
    const cacheada = UserConfigurationModel();

    setUp(() {
      remote = _Remote();
      local = _Local();
      red = _Red();
      repo = UserRepositoryImpl(
        remoteDataSource: remote,
        localDataSource: local,
        networkInfo: red,
      );
      when(() => red.isConnected).thenAnswer((_) async => true);
      when(() => remote.getUserConfiguration())
          .thenThrow(const NetworkException('Sin conexión'));
    });

    test('NetworkException con caché → devuelve la config guardada', () async {
      when(() => local.getCachedUserConfiguration())
          .thenAnswer((_) async => cacheada);

      final r = await repo.getUserConfiguration();

      expect(r.isRight(), isTrue);
      expect(r.getOrElse((_) => throw 'no'), same(cacheada));
    });

    test('NetworkException sin caché → NetworkFailure (transitorio)', () async {
      when(() => local.getCachedUserConfiguration())
          .thenAnswer((_) async => null);

      final r = await repo.getUserConfiguration();

      expect(r.getLeft().toNullable(), isA<NetworkFailure>());
    });
  });
}
