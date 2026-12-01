import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/features/queue/data/services/queue_sync_service.dart';
import 'package:wms_app/features/queue/domain/entities/queue_item_entity.dart';
import 'package:wms_app/features/queue/domain/repositories/queue_repository_inter.dart';

class _MockRepo extends Mock implements QueueRepositoryInter {}

class _MockNetwork extends Mock implements NetworkInfo {}

void main() {
  late _MockRepo repo;
  late _MockNetwork network;
  late QueueSyncService service;

  setUpAll(() => registerFallbackValue(Duration.zero));

  setUp(() {
    repo = _MockRepo();
    network = _MockNetwork();
    when(() => repo.recoverInterruptedItems()).thenAnswer((_) async {});
    when(() => repo.purgeOldDoneItems(any())).thenAnswer((_) async {});
    when(
      () => repo.watchAll(),
    ).thenAnswer((_) => Stream.value(<QueueItemEntity>[]));
    when(() => network.isConnected).thenAnswer((_) async => true);
    service = QueueSyncService(repo, network);
  });

  tearDown(() => service.stop());

  // watchAll() consulta SQLite cada 500 ms mientras haya alguien suscrito.
  test('arrancar no deja la cola suscrita a watchAll', () async {
    await service.start(observeLifecycle: false);

    expect(service.isRunning, isTrue);
    verifyNever(() => repo.watchAll());
  });

  test('solo lee la cola al intentar enviar', () async {
    await service.start(observeLifecycle: false);
    await service.releaseQueue();

    verify(() => repo.watchAll()).called(1);
  });

  test('stop la detiene y se puede volver a arrancar', () async {
    await service.start(observeLifecycle: false);
    await service.stop();
    expect(service.isRunning, isFalse);

    await service.start(observeLifecycle: false);
    expect(service.isRunning, isTrue);
  });
}
