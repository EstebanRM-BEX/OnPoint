import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:wms_app/injection_container.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/core/error/exceptions.dart';
import 'package:wms_app/core/error/failures.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/queue/queue.dart';
import 'package:wms_app/features/expedition/data/datasources/expedition_local_data_source.dart';
import 'package:wms_app/features/expedition/data/datasources/expedition_remote_data_source.dart';
import 'package:wms_app/features/expedition/data/models/item_expedicion_model.dart';
import 'package:wms_app/features/expedition/data/models/item_suelto_expedicion_model.dart';
import 'package:wms_app/features/expedition/data/models/paquete_expedicion_model.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_detail.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_fetch_result.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_pedido.dart';
import 'package:wms_app/features/expedition/domain/repositories/expedition_repository.dart';
import 'package:wms_app/src/presentation/views/transferencias/data/transferencias_repository.dart';

@LazySingleton(as: ExpeditionRepository)
class ExpeditionRepositoryImpl implements ExpeditionRepository {
  final ExpeditionRemoteDataSource remoteDataSource;
  final ExpeditionLocalDataSource localDataSource;
  final NetworkInfo networkInfo;
  final TransferenciasRepository transferRepository;

  ExpeditionRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
    required this.networkInfo,
    required this.transferRepository,
  });

  @override
  Future<Either<Failure, ExpedicionFetchResult>> fetchExpediciones({
    required bool isLoadinDialog,
  }) async {
    if (!await networkInfo.isConnected) {
      return const Left(NetworkFailure('No hay conexión a Internet'));
    }

    try {
      final response = await remoteDataSource.fetchExpediciones(
        isLoadinDialog: isLoadinDialog,
      );
      final pedidos = response.result;

      // Expediciones con validaciones sin conexión pendientes de enviar: NO se
      // borran ni se sobreescriben con el snapshot del backend; su verdad local
      // manda hasta que el coordinator las sincronice. El resto se reemplaza
      // entero (el backend manda la foto completa de lo pendiente).
      final keep = await localDataSource.getExpedicionIdsConPendientes();

      // Va después del fetch (no antes) para no dejar la lista vacía si la
      // petición falla, y también cuando `pedidos` viene vacío.
      await localDataSource.limpiarExpedicionesExcepto(keep);

      // Solo persistimos las expediciones que NO estamos preservando localmente.
      final pedidosAGuardar =
          pedidos.where((p) => !keep.contains(p.expeditionId)).toList();

      if (pedidosAGuardar.isNotEmpty) {
        await localDataSource.saveExpediciones(pedidosAGuardar);

        // itemsPackValidados/Pendientes siempre vienen de
        // ExpedicionPedidoModel.fromJson, que los puebla con
        // PaqueteExpedicionModel (y sus items con ItemExpedicionModel) — el
        // cast es seguro dentro de este flujo (remoto → persistencia local).
        for (final pedido in pedidosAGuardar) {
          if (pedido.expeditionId == null) continue;

          final paquetes = <PaqueteExpedicionModel>[
            ...pedido.itemsPackValidados.cast<PaqueteExpedicionModel>(),
            ...pedido.itemsPackPendientes.cast<PaqueteExpedicionModel>(),
          ];

          await localDataSource.savePaquetesForExpedicion(
            pedido.expeditionId!,
            paquetes,
          );

          for (final paquete in paquetes) {
            if (paquete.packingId == null) continue;
            await localDataSource.saveItemsForPaquete(
              paquete.packingId!,
              paquete.items.cast<ItemExpedicionModel>(),
            );
          }

          // items_validados/items_pendientes: productos sueltos (sin
          // paquete) de este pedido, mismo cast seguro que arriba.
          final itemsSueltos = <ItemSueltoExpedicionModel>[
            ...pedido.itemsValidados.cast<ItemSueltoExpedicionModel>(),
            ...pedido.itemsPendientes.cast<ItemSueltoExpedicionModel>(),
          ];
          await localDataSource.saveItemsSueltosForExpedicion(
            pedido.expeditionId!,
            itemsSueltos,
          );
        }
      }

      final localPedidos = await localDataSource.getExpedicionesFromDb();

      return Right(ExpedicionFetchResult(
        expediciones: localPedidos,
        needsUpdate: response.updateVersion ?? false,
        secuencia: response.secuencia,
        placa: response.placa,
      ));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on CacheException catch (e) {
      return Left(CacheFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('Error al obtener expediciones: $e'));
    }
  }

  @override
  Future<Either<Failure, List<ExpedicionPedido>>> getExpedicionesFromDb() async {
    try {
      final localPedidos = await localDataSource.getExpedicionesFromDb();
      return Right(localPedidos);
    } on CacheException catch (e) {
      return Left(CacheFailure(e.message));
    } catch (e) {
      return Left(CacheFailure('Error al leer expediciones locales: $e'));
    }
  }

  // ── asignarResponsable ────────────────────────────────────────────────────
  // Mismo flujo que _onAssignUserToPedido + _onStartOrStopTimePedido de
  // PackingPedidoBloc: asignar responsable, actualizar local, iniciar tiempo
  // (local primero, luego request remoto), releer y retornar el pedido.
  @override
  Future<Either<Failure, ExpedicionPedido>> asignarResponsable(
      int expeditionId) async {
    try {
      final userId = await PrefUtils.getUserId();
      final userName = await PrefUtils.getUserName();

      final ok = await transferRepository.assignUserToTransfer(
        false,
        userId,
        expeditionId,
      );

      if (!ok) {
        return const Left(
            ServerFailure('La expedición ya tiene un responsable asignado'));
      }

      await localDataSource.updateResponsable(expeditionId, userId, userName);

      final time = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
      await localDataSource.updateStartTime(expeditionId, time);
      await transferRepository.sendTime(
        expeditionId,
        'start_time_transfer',
        time,
        false,
      );

      final updated = await localDataSource.getExpedicionById(expeditionId);
      if (updated == null) {
        return const Left(
            CacheFailure('No se encontró la expedición actualizada'));
      }
      return Right(updated);
    } on CacheException catch (e) {
      return Left(CacheFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('Error al asignar responsable: $e'));
    }
  }

  @override
  Future<Either<Failure, ExpedicionDetail>> getExpedicionDetail(
      int expeditionId) async {
    try {
      final detail = await localDataSource.getExpedicionDetail(expeditionId);
      if (detail == null) {
        return const Left(CacheFailure('No se encontró la expedición'));
      }
      return Right(detail);
    } on CacheException catch (e) {
      return Left(CacheFailure(e.message));
    } catch (e) {
      return Left(CacheFailure('Error al obtener el detalle: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> validarPaquete({
    required int expeditionId,
    required int packingId,
  }) async {
    try {
      final expedicion = await localDataSource.getExpedicionById(expeditionId);
      debugPrint('🔴 [validarPaquete] expedicion: ${expedicion?.nombre}');
      debugPrint('🔴 [validarPaquete] packingId buscado: $packingId');
      debugPrint('🔴 [validarPaquete] itemsPackPendientes count: ${expedicion?.itemsPackPendientes.length}');
      if (expedicion != null) {
        for (var p in expedicion.itemsPackPendientes) {
          debugPrint('🔴 [validarPaquete] - paquete: id=${p.packingId}, name=${p.packageName}');
        }
      }
      final paquete = expedicion?.itemsPackPendientes
          .where((p) => p.packingId == packingId)
          .firstOrNull;
      debugPrint('🔴 [validarPaquete] paquete encontrado: ${paquete?.packageName}');

      // Sin conexión: se valida local marcado como pendiente de enviar; el
      // coordinator lo reintenta solo cuando vuelva la red.
      if (!await networkInfo.isConnected) {
        await localDataSource.actualizarValidacionPaquete(packingId, true,
            syncPending: true);
        await _enqueueValidationItem(
          expeditionId: expeditionId,
          packingId: packingId,
          paqueteName: paquete?.packageName ?? 'Paquete',
          expedicionName: expedicion?.nombre ?? 'Expedición #$expeditionId',
        );
        return const Right(unit);
      }

      try {
        final ok = await remoteDataSource.validarPaquete(
          expeditionId: expeditionId,
          packingId: packingId,
        );
        if (!ok) {
          return const Left(ServerFailure('No se pudo validar el paquete'));
        }
        await localDataSource.actualizarValidacionPaquete(packingId, true);
        return const Right(unit);
      } on ServerException catch (e) {
        // Error de negocio del backend (rechazo): se muestra al operario.
        return Left(ServerFailure(e.message));
      } on NetworkException catch (_) {
        // Sin conexión real con el servidor (o red caída a mitad del envío):
        // validamos local y encolamos para que el coordinator lo reintente.
        await localDataSource.actualizarValidacionPaquete(packingId, true,
            syncPending: true);
        await _enqueueValidationItem(
          expeditionId: expeditionId,
          packingId: packingId,
          paqueteName: paquete?.packageName ?? 'Paquete',
          expedicionName: expedicion?.nombre ?? 'Expedición #$expeditionId',
        );
        return const Right(unit);
      }
    } catch (e) {
      return Left(ServerFailure('Error al validar el paquete: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> validarItemSuelto({
    required int expeditionId,
    required int packingId,
  }) async {
    try {
      final expedicion = await localDataSource.getExpedicionById(expeditionId);
      debugPrint('🔴 [validarItemSuelto] expedicion: ${expedicion?.nombre}');
      debugPrint('🔴 [validarItemSuelto] packingId buscado: $packingId');
      debugPrint('🔴 [validarItemSuelto] itemsPendientes count: ${expedicion?.itemsPendientes.length}');
      if (expedicion != null) {
        for (var i in expedicion.itemsPendientes) {
          debugPrint('🔴 [validarItemSuelto] - item: id=${i.packingId}, name=${i.productName}');
        }
      }
      final item = expedicion?.itemsPendientes
          .where((i) => i.packingId == packingId)
          .firstOrNull;
      debugPrint('🔴 [validarItemSuelto] item encontrado: ${item?.productName}');

      if (!await networkInfo.isConnected) {
        await localDataSource.actualizarValidacionItemSuelto(
            expeditionId, packingId, true,
            syncPending: true);
        await _enqueueValidationItem(
          expeditionId: expeditionId,
          packingId: packingId,
          paqueteName: item?.productName ?? 'Producto',
          expedicionName: expedicion?.nombre ?? 'Expedición #$expeditionId',
        );
        return const Right(unit);
      }

      try {
        final ok = await remoteDataSource.validarItemSuelto(
          expeditionId: expeditionId,
          packingId: packingId,
        );
        if (!ok) {
          return const Left(ServerFailure('No se pudo validar el producto'));
        }
        await localDataSource.actualizarValidacionItemSuelto(
            expeditionId, packingId, true);
        return const Right(unit);
      } on ServerException catch (e) {
        return Left(ServerFailure(e.message));
      } on NetworkException catch (_) {
        await localDataSource.actualizarValidacionItemSuelto(
            expeditionId, packingId, true,
            syncPending: true);
        await _enqueueValidationItem(
          expeditionId: expeditionId,
          packingId: packingId,
          paqueteName: item?.productName ?? 'Producto',
          expedicionName: expedicion?.nombre ?? 'Expedición #$expeditionId',
        );
        return const Right(unit);
      }
    } catch (e) {
      return Left(ServerFailure('Error al validar el producto: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> validarMultiple({
    required int expeditionId,
    required List<int> packingIdsPaquetes,
    required List<int> packingIdsItemsSueltos,
  }) async {
    debugPrint('🔷 [validarMultiple] Iniciando validación múltiple. ExpeditionId: $expeditionId, Paquetes: ${packingIdsPaquetes.length}, Items: ${packingIdsItemsSueltos.length}');
    final todos = [...packingIdsPaquetes, ...packingIdsItemsSueltos];
    if (todos.isEmpty) {
      return const Left(ServerFailure('No hay elementos seleccionados'));
    }

    // Marca la selección completa como validada local; [syncPending] decide si
    // queda pendiente de enviar (offline / fallo transitorio) o ya sincronizada.
    Future<void> marcarLocal({required bool syncPending}) async {
      for (final packingId in packingIdsPaquetes) {
        await localDataSource.actualizarValidacionPaquete(packingId, true,
            syncPending: syncPending);
      }
      for (final packingId in packingIdsItemsSueltos) {
        await localDataSource.actualizarValidacionItemSuelto(
            expeditionId, packingId, true,
            syncPending: syncPending);
      }
    }

    try {
      debugPrint('🔷 [validarMultiple INNER] Verificando conexión...');
      if (!await networkInfo.isConnected) {
        debugPrint('🔷 [validarMultiple INNER] SIN CONEXIÓN - marcando local');
        await marcarLocal(syncPending: true);

        final expedicion = await localDataSource.getExpedicionById(expeditionId);
        final expedicionName = expedicion?.nombre ?? 'Expedición #$expeditionId';

        // Encolar cada paquete por separado
        for (final packingId in packingIdsPaquetes) {
          final paquete = expedicion?.itemsPackPendientes
              .where((p) => p.packingId == packingId)
              .firstOrNull;
          await _enqueueValidationItem(
            expeditionId: expeditionId,
            packingId: packingId,
            paqueteName: paquete?.packageName ?? 'Paquete',
            expedicionName: expedicionName,
          );
        }

        // Encolar cada item suelto por separado
        for (final packingId in packingIdsItemsSueltos) {
          final item = expedicion?.itemsPendientes
              .where((i) => i.packingId == packingId)
              .firstOrNull;
          await _enqueueValidationItem(
            expeditionId: expeditionId,
            packingId: packingId,
            paqueteName: item?.productName ?? 'Producto',
            expedicionName: expedicionName,
          );
        }

        return const Right(unit);
      }

      debugPrint('🔷 [validarMultiple INNER] CON CONEXIÓN - llamando remoteDataSource');
      try {
        final ok = await remoteDataSource.validarMultiple(
          expeditionId: expeditionId,
          packingIds: todos,
        );
        debugPrint('🔷 [validarMultiple INNER] Respuesta: $ok');
        if (!ok) {
          return const Left(ServerFailure('No se pudo validar la selección'));
        }
        await marcarLocal(syncPending: false);
        return const Right(unit);
      } on ServerException catch (e) {
        debugPrint('🔷 [validarMultiple INNER] ServerException: ${e.message}');
        return Left(ServerFailure(e.message));
      } on NetworkException catch (e) {
        debugPrint('🔷 [validarMultiple INNER] NetworkException: ${e.message}');
        debugPrint('🔴 [Expedición] NetworkException capturada: ${e.message}');
        debugPrint('🔴 [Expedición] ExpeditionId: $expeditionId, Paquetes: ${packingIdsPaquetes.length}, Items: ${packingIdsItemsSueltos.length}');
        await marcarLocal(syncPending: true);
        debugPrint('🔴 [Expedición] Marcado como pendiente localmente');

        final expedicion = await localDataSource.getExpedicionById(expeditionId);
        final expedicionName = expedicion?.nombre ?? 'Expedición #$expeditionId';

        // Encolar cada paquete por separado
        for (final packingId in packingIdsPaquetes) {
          final paquete = expedicion?.itemsPackPendientes
              .where((p) => p.packingId == packingId)
              .firstOrNull;
          await _enqueueValidationItem(
            expeditionId: expeditionId,
            packingId: packingId,
            paqueteName: paquete?.packageName ?? 'Paquete',
            expedicionName: expedicionName,
          );
        }

        // Encolar cada item suelto por separado
        for (final packingId in packingIdsItemsSueltos) {
          final item = expedicion?.itemsPendientes
              .where((i) => i.packingId == packingId)
              .firstOrNull;
          await _enqueueValidationItem(
            expeditionId: expeditionId,
            packingId: packingId,
            paqueteName: item?.productName ?? 'Producto',
            expedicionName: expedicionName,
          );
        }

        debugPrint('📋 [Expedición] Retornando Right(unit)');
        return const Right(unit);
      }
    } catch (e, stackTrace) {
      debugPrint('🔴 [validarMultiple OUTER] Excepción no capturada: $e');
      debugPrint('📍 [validarMultiple OUTER] Stack: $stackTrace');
      return Left(ServerFailure('Error al validar la selección: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> deshacerPaquete({
    required int expeditionId,
    required int packingId,
  }) async {
    try {
      // Si estaba validado sin conexión (nunca llegó al backend), deshacer es
      // solo revertir el estado local; no hay nada que devolver en Odoo.
      final pendientes = await localDataSource.getPaquetesPendientesSync();
      final eraOffline = pendientes.any((p) => p.packingId == packingId);
      if (eraOffline) {
        await localDataSource.actualizarValidacionPaquete(packingId, false);
        return const Right(unit);
      }

      final ok = await remoteDataSource.deshacerPaquete(
        expeditionId: expeditionId,
        packingId: packingId,
      );
      if (!ok) {
        return const Left(
            ServerFailure('No se pudo deshacer la validación del paquete'));
      }
      await localDataSource.actualizarValidacionPaquete(packingId, false);
      return const Right(unit);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(
          ServerFailure('Error al deshacer la validación del paquete: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> deshacerItemSuelto({
    required int expeditionId,
    required int packingId,
  }) async {
    try {
      final pendientes = await localDataSource.getItemsSueltosPendientesSync();
      final eraOffline = pendientes.any(
          (i) => i.packingId == packingId && i.expeditionId == expeditionId);
      if (eraOffline) {
        await localDataSource.actualizarValidacionItemSuelto(
            expeditionId, packingId, false);
        return const Right(unit);
      }

      final ok = await remoteDataSource.deshacerItemSuelto(
        expeditionId: expeditionId,
        packingId: packingId,
      );
      if (!ok) {
        return const Left(
            ServerFailure('No se pudo deshacer la validación del producto'));
      }
      await localDataSource.actualizarValidacionItemSuelto(
          expeditionId, packingId, false);
      return const Right(unit);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(
          ServerFailure('Error al deshacer la validación del producto: $e'));
    }
  }

  // ── confirmarPedido ───────────────────────────────────────────────────────
  // El flujo normal ya no pasa por complete_transfer de transferencias: usa
  // api/complete_out, propio de expedition. El reintento por productos
  // vencidos sigue yendo a complete_transfer/expire (confirmationValidate),
  // que es el único endpoint /expire disponible hoy.
  @override
  Future<Either<Failure, Unit>> confirmarPedido({
    required int expeditionId,
    bool forzarVencidos = false,
    bool crearBackorder = false,
  }) async {
    try {
      if (forzarVencidos) {
        final response = await transferRepository.confirmationValidate(
            expeditionId, crearBackorder, false);

        if (response.result?.code != 200) {
          return Left(ServerFailure(
              response.result?.msg ?? 'Error al confirmar la expedición'));
        }
      } else {
        // Lanza ServerException con el msg del backend si no responde 200;
        // ese msg es el que la UI inspecta para detectar vencidos.
        await remoteDataSource.confirmarPedido(
          expeditionId: expeditionId,
          crearBackorder: crearBackorder,
        );
      }

      final time = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
      await localDataSource.marcarPedidoTerminado(expeditionId, time);
      await transferRepository.sendTime(
        expeditionId,
        'end_time_transfer',
        time,
        false,
      );

      return const Right(unit);
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('Error al confirmar la expedición: $e'));
    }
  }

  /// Encola una validación de expedición para reintento cuando vuelva la conexión.
  Future<void> _enqueueValidationItem({
    required int expeditionId,
    required int packingId,
    required String paqueteName,
    required String expedicionName,
  }) async {
    try {
      debugPrint('🔴 [_enqueueValidationItem] expedicionName: $expedicionName');
      debugPrint('🔴 [_enqueueValidationItem] paqueteName: $paqueteName');

      final queueRepo = getIt<QueueRepositoryInter>();
      final subtitle = '$expedicionName | $paqueteName';
      debugPrint('🔴 [_enqueueValidationItem] subtitle: $subtitle');

      await queueRepo.enqueueItem(
        operation: 'expedition.validate',
        payload: {
          'endpoint': '/op/api/send_out',
          'body': {
            "params": {
              "device_id": await PrefUtils.getMacPDA(),
              "expedition_id": expeditionId,
              "packing_id": [packingId],
            }
          }
        },
        priority: QueuePriority.normal,
        title: 'Expedición',
        subtitle: subtitle,
      );
      debugPrint('✅ Validación encolada: $paqueteName para expedición $expedicionName');
    } catch (e, st) {
      debugPrint('⚠️ Error enqueueing validación: $e');
      debugPrint('⚠️ Stack: $st');
    }
  }

}
