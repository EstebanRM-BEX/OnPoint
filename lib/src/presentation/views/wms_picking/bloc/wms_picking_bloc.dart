// ignore_for_file: unnecessary_type_check, unnecessary_null_comparison, avoid_print, unnecessary_import, unrelated_type_equality_checks, use_build_context_synchronously


import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/user/domain/entities/user_novelty.dart';
import 'package:wms_app/core/services/novedades_cache_service.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/src/presentation/views/wms_picking/data/wms_picking_repository.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/item_picking_request.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/history/models/batch_history_id_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/history/models/hisotry_done_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/product_template_model.dart';
import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:meta/meta.dart';
import 'package:wms_app/core/bloc/safe_bloc_mixin.dart';

part 'wms_picking_event.dart';
part 'wms_picking_state.dart';

class WMSPickingBloc extends Bloc<PickingEvent, PickingState> with SafeBlocMixin<PickingEvent, PickingState> {
  //*batchs
  List<BatchsModel> listOfBatchs = [];
  // Encabezados secuencia_wms / placa_wms de la última respuesta de /batchs.
  String secuencia = '';
  String placa = '';
  List<BatchsModel> filteredBatchs = []; // Lista para los productos filtrados
  List<BatchsModel> listOfBatchsByComponents = [];
  List<BatchsModel> filteredBatchsByComponents =
      []; // Lista para los productos filtrados

  List<HistoryBatch> historyBatchs = []; // Lista para los productos filtrados
  List<HistoryBatch> filtersHistoryBatchs =
      []; // Lista para los productos filtrados

  List<Novedad> listOfNovedades = [];
  bool isKeyboardVisible = false;
  List<Origin> listOfOrigins = [];

  String scannedToDo = '';

  HistoryBatchId historyBatchId = HistoryBatchId();

  WmsPickingRepository wmsPickingRepository = WmsPickingRepository();

  //*controller para la busqueda
  TextEditingController searchController = TextEditingController();
  TextEditingController searchHistoryController = TextEditingController();

  //*instancia de la base de datos
  final DataBaseSqlite _databas = DataBaseSqlite();

  //*conectividad: para proteger pendientes offline al refrescar la lista
  final NetworkInfo _networkInfo = getIt<NetworkInfo>();

  WMSPickingBloc() : super(ProductspickingInitial()) {
    //*obtener todos los batchs desde odoo
    on<LoadAllBatchsEvent>(_onLoadAllBatchsEvent);
    //*obtener todos los batchs desde de picking por componentes
    on<LoadAllBatchsByComponentsEvent>(_onLoadAllBatchsByComponentsEvent);
    //*obtener todos los batchs desde el historial de odoo
    on<LoadHistoryBatchsEvent>(_onLoadHistoryBatchsEvent);
    //*obtener un batch por id del hisorial
    on<LoadHistoryBatchIdEvent>(_onLoadHistoryBatchIdEvent);

    //*Buscar un batch en el historial
    on<SearchBatchHistoryEvent>(_onSearchBacthHistoryEvent);
    // *filtrar por estado los batchs desde SQLite
    on<FilterBatchesBStatusEvent>(_onFilterBatchesBStatusEvent);
    //evento para obtener todas las novedades desde odoo
    on<LoadAllNovedades>(_onLoadAllNovedadesEvent);

    on<LoadDocOriginsEvent>(_onLoadDocOriginsEvent);
  }

  void _onLoadDocOriginsEvent(
      LoadDocOriginsEvent event, Emitter<PickingState> emit) async {
    try {
      final batchsFromDB = await _databas.docOriginRepository
          .getAllOriginsByIdBatch(event.idBatch, 'picking');

      listOfOrigins.clear();

      listOfOrigins = batchsFromDB;
      debugPrint('listOfOrigins: ${listOfOrigins.length}');

      emit(LoadDocOriginsState(listOfOrigins: listOfOrigins));
    } catch (e, s) {
      debugPrint('Error LoadDocOriginsEvent: $e, $s');
    }
  }

  //*metodo para cargar todas las novedades

  void _onLoadAllNovedadesEvent(
      LoadAllNovedades event, Emitter<PickingState> emit) async {
    try {
      emit(LoadLoadingNovedadesState());
      final response = await getIt<NovedadesCacheService>().getAll();
      listOfNovedades = response;
      debugPrint("novedades: ${listOfNovedades.length}");
      emit(LoadSuccessNovedadesState(listOfNovedades: listOfNovedades));
    } catch (e, s) {
      debugPrint("Error en __onLoadAllNovedadesEvent: $e, $s");
      emit(LoadFailureNovedadesState(message: 'Error al cargar novedades'));
    }
  }

  void _onFilterBatchesBStatusEvent(
      FilterBatchesBStatusEvent event, Emitter<PickingState> emit) async {
    final int userId = await PrefUtils.getUserId();

    final batchsFromDB =
        await _databas.batchPickingRepository.getAllBatchs(userId, event.type);

    if (event.type == 'components') {
      filteredBatchsByComponents.clear();
      filteredBatchsByComponents = batchsFromDB;
    } else {
      filteredBatchs.clear();
      filteredBatchs = batchsFromDB;
    }

    emit(LoadBatchsSuccesBDState(
        listOfBatchs: event.type == 'components'
            ? filteredBatchsByComponents
            : filteredBatchs));
  }

  void _onLoadAllBatchsEvent(
      LoadAllBatchsEvent event, Emitter<PickingState> emit) async {
    try {
      emit(BatchsPickingLoadingState());

      // --- PROTECCIÓN DE PENDIENTES OFFLINE ---
      // Antes de borrar la data local (delePicking), aseguramos que no se
      // pierdan productos separados sin conexión (is_send_odoo = 0).
      final locales = await _databas.getProducts('batch');
      final pendientes = locales.where((p) => p.isSendOdoo == 0).toList();
      if (pendientes.isNotEmpty) {
        if (await _networkInfo.isConnected) {
          // hay conexión → los enviamos primero, luego sí refrescamos
          for (final product in pendientes) {
            await _sendPendingBatchToOdoo(product, 'batch');
          }
        } else {
          // sin conexión → NO borramos nada; avisamos y restauramos la lista
          // local (no destructivo), dejando los pendientes intactos.
          emit(BatchRefreshBlockedPendingState(pendientes.length));
          add(FilterBatchesBStatusEvent('', 'batch'));
          return;
        }
      }

      await DataBaseSqlite().delePicking('batch');

      final response = await wmsPickingRepository.resBatchs(
        event.isLoadinDialog,
      );
      secuencia = response.secuencia;
      placa = response.placa;

      listOfBatchs.clear();
      filteredBatchs.clear();

      if (response.result != null && response.result is List) {
        int userId = await PrefUtils.getUserId();
        listOfBatchs.addAll(response.result ?? []);

        if ((response.updateVersion ?? false) == true) {
          emit(NeedUpdateVersionState());
        }

        if (listOfBatchs.isNotEmpty) {
          //LIMPIAMOS LA BD

          await DataBaseSqlite()
              .batchPickingRepository
              .insertAllBatches(listOfBatchs, userId, 'batch');

          // Convertir el mapa en una lista de productos únicos con cantidades sumadas
          final productsIterable =
              _extractAllProducts(listOfBatchs).toList(growable: false);

          final originsIterable =
              _extractAllOrigins(listOfBatchs).toList(growable: false);

          final allBarcodes = _extractAllBarcodes(response.result ?? [])
              .toList(growable: false);

          // debugPrint('response muelles: ${responseMuelles.length}');
          debugPrint('productsToInsert: ${productsIterable.length}');
          debugPrint('allBarcodes: ${allBarcodes.length}');
          debugPrint('originsIterable: ${originsIterable.length}');
          // Enviar la lista agrupada a insertBatchProducts
          await DataBaseSqlite()
              .insertBatchProducts(productsIterable, event.type);

          await DataBaseSqlite()
              .docOriginRepository
              .insertAllDocsOrigins(originsIterable, 'batch');

          if (allBarcodes.isNotEmpty) {
            // Enviar la lista agrupada a insertBarcodesPackageProduct
            await DataBaseSqlite()
                .barcodesPackagesRepository
                .insertOrUpdateBarcodes(allBarcodes, 'batch');
          }

          // //* Carga los batches desde la base de datos
          add(FilterBatchesBStatusEvent(
            '',
            'batch',
          ));
        }

        emit(LoadBatchsSuccesState(listOfBatchs: listOfBatchs));
      } else {
        debugPrint('Error resBatchs: response is null');
      }
    } catch (e, s) {
      debugPrint('Error LoadAllBatchsEvent: $e, $s');
      emit(BatchsPickingErrorState(e.toString()));
    }
  }

  //* reenvía un producto batch pendiente a odoo (guardado sin conexion).
  //* Sin acceso a la config de permisos aquí: recortamos el exceso a lo
  //* solicitado (comportamiento seguro por defecto para tipo 'batch').
  Future<bool> _sendPendingBatchToOdoo(
      ProductsBatch product, String type) async {
    try {
      final double cantidadSeparada = (product.quantitySeparate ?? 0).toDouble();
      final double cantidadSolicitada = (product.quantity ?? 0).toDouble();
      final double cantidadFinal = cantidadSeparada > cantidadSolicitada
          ? cantidadSolicitada
          : cantidadSeparada;

      final userid = await PrefUtils.getUserId();
      final batchDB =
          await _databas.getBatchWithProducts(product.batchId ?? 0, type);

      final response = await wmsPickingRepository.sendPicking(
        tipoPicking: type,
        idBatch: product.batchId ?? 0,
        timeTotal: 0.0,
        cantItemsSeparados: batchDB?.batch?.productSeparateQty ?? 0,
        listItem: [
          Item(
            idMove: product.idMove ?? 0,
            productId: product.idProduct ?? 0,
            lote: product.lotId ?? '',
            cantidad: cantidadFinal,
            novedad: product.observation == ""
                ? 'Sin novedad'
                : product.observation ?? '',
            timeLine: product.timeSeparate == null
                ? 30.0
                : product.timeSeparate.toDouble(),
            muelle: product.muelleId ?? 0,
            idOperario: userid,
            fechaTransaccion:
                product.fechaTransaccion ?? DateTime.now().toString(),
          ),
        ],
      );

      if (response.result?.code == 200) {
        await _databas.setFieldTableBatchProducts(
          product.batchId ?? 0,
          product.idProduct ?? 0,
          'is_send_odoo',
          1,
          product.idMove ?? 0,
          type,
        );
        return true;
      }
      return false;
    } catch (e, s) {
      debugPrint("❌ Error en _sendPendingBatchToOdoo $e -> $s");
      return false;
    }
  }

  void _onLoadAllBatchsByComponentsEvent(
      LoadAllBatchsByComponentsEvent event, Emitter<PickingState> emit) async {
    try {
      emit(BatchsPickingLoadingState());

      final response = await wmsPickingRepository.resBatchsByComponents(
        event.isLoadinDialog,
      );

      // HTTP 200 con code == 400 y msg de negocio (p.ej. "El usuario no tiene
      // zonas asignadas"): antes quedaba como lista vacía silenciosa.
      if (response.code == 400) {
        emit(BatchsPickingErrorState(
            response.msg ?? 'No se pudieron cargar los batches.'));
        return;
      }

      listOfBatchsByComponents.clear();
      filteredBatchsByComponents.clear();

      if (response.result != null && response.result is List) {
        int userId = await PrefUtils.getUserId();
        listOfBatchsByComponents.addAll(response.result ?? []);

        if ((response.updateVersion ?? false) == true) {
          emit(NeedUpdateVersionState());
        }

        if (listOfBatchsByComponents.isNotEmpty) {
          await DataBaseSqlite()
              .batchPickingRepository
              .insertAllBatches(listOfBatchsByComponents, userId, 'components');
          // Convertir el mapa en una lista de productos únicos con cantidades sumadas
          final productsIterable = _extractAllProducts(listOfBatchsByComponents)
              .toList(growable: false);

          final originsIterable = _extractAllOrigins(listOfBatchsByComponents)
              .toList(growable: false);

          final allBarcodes = _extractAllBarcodes(response.result ?? [])
              .toList(growable: false);

          // debugPrint('response muelles: ${responseMuelles.length}');
          debugPrint('productsToInsert: ${productsIterable.length}');
          debugPrint('allBarcodes: ${allBarcodes.length}');
          debugPrint('originsIterable: ${originsIterable.length}');
          // Enviar la lista agrupada a insertBatchProducts
          await DataBaseSqlite()
              .insertBatchProducts(productsIterable, 'components');

          await DataBaseSqlite()
              .docOriginRepository
              .insertAllDocsOrigins(originsIterable, 'components');
          if (allBarcodes.isNotEmpty) {
            // Enviar la lista agrupada a insertBarcodesPackageProduct
            await DataBaseSqlite()
                .barcodesPackagesRepository
                .insertOrUpdateBarcodes(allBarcodes, 'components');
          }

          // //* Carga los batches desde la base de datos
          add(FilterBatchesBStatusEvent(
            '',
            'components',
          ));
        }

        emit(LoadBatchsSuccesState(listOfBatchs: listOfBatchsByComponents));
      } else {
        debugPrint('Error resBatchs: response is null');
      }
    } catch (e, s) {
      debugPrint('Error LoadAllBatchsEvent: $e, $s');
      emit(BatchsPickingErrorState(e.toString()));
    }
  }

  Iterable<Barcodes> _extractAllBarcodes(List<BatchsModel> batches) sync* {
    for (final batch in batches) {
      if (batch.listItems == null) continue;

      for (final product in batch.listItems!) {
        if (product.productPacking != null) {
          yield* product.productPacking!;
        }
        if (product.otherBarcode != null) {
          yield* product.otherBarcode!;
        }
      }
    }
  }

  Iterable<Origin> _extractAllOrigins(List<BatchsModel> batches) {
    return batches.expand((batch) {
      final origins = batch.origin ?? [];
      return origins.where((p) => p.id != null && p.name != null).map((p) {
        return Origin(id: p.id!, name: p.name!, idBatch: batch.id);
      });
    });
  }

  Iterable<ProductsBatch> _extractAllProducts(List<BatchsModel> batches) sync* {
    for (final batch in batches) {
      if (batch.listItems != null) {
        yield* batch.listItems!;
      }
    }
  }

  void _onLoadHistoryBatchsEvent(
      LoadHistoryBatchsEvent event, Emitter<PickingState> emit) async {
    try {
      debugPrint('date: ${event.date}');
      emit(BatchsPickingLoadingState());

      final response = await wmsPickingRepository.resBatchsHistory(
        event.isLoadinDialog,
        event.date,
      );

      if (response != null && response is List) {
        historyBatchs.clear();
        filtersHistoryBatchs.clear();
        historyBatchs.addAll(response);
        filtersHistoryBatchs.addAll(response);

        emit(LoadHistoryBatchState(listOfBatchs: filtersHistoryBatchs));
      } else {
        debugPrint('Error resHistoryBatchs: response is null');
      }
    } catch (e, s) {
      debugPrint('Error LoadHistoryBatchsEvent: $e, $s');
      emit(BatchsPickingErrorState(e.toString()));
    }
  }

  void _onLoadHistoryBatchIdEvent(
      LoadHistoryBatchIdEvent event, Emitter<PickingState> emit) async {
    try {
      emit(BatchHistoryLoadingState());

      final response = await wmsPickingRepository.getBatchById(
        event.isLoadinDialog,
        event.batchId,
      );

      if (response != null && response is HistoryBatchId) {
        historyBatchId = HistoryBatchId();
        historyBatchId = response;
        emit(BatchHistoryLoadedState(historyBatchId));
      } else {
        debugPrint('Error resHistoryBatchs: response is null');
      }
    } catch (e, s) {
      debugPrint('Error LoadHistoryBatchsEvent: $e, $s');
      emit(BatchsPickingErrorState(e.toString()));
    }
  }

  void _onSearchBacthHistoryEvent(
      SearchBatchHistoryEvent event, Emitter<PickingState> emit) async {
    final query = event.query.toLowerCase();

    if (query.isEmpty) {
      filtersHistoryBatchs = historyBatchs;
    } else {
      filtersHistoryBatchs = historyBatchs.where((batch) {
        return batch.name?.toLowerCase().contains(query) ?? false;
      }).toList();
    }

    emit(LoadHistoryBatchState(listOfBatchs: filtersHistoryBatchs));
  }
}
