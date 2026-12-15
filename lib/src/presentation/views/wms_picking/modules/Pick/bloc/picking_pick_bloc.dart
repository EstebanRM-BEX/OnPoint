// ignore_for_file: prefer_is_empty

import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/features/user/data/models/user_configuration_model.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/core/utils/formats_utils.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/user/domain/entities/user_novelty.dart';
import 'package:wms_app/core/services/configuracion_cache_service.dart';
import 'package:wms_app/core/services/novedades_cache_service.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/features/inventario/domain/usecases/get_url_imagen_producto.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/src/presentation/views/transferencias/data/transferencias_repository.dart';
import 'package:wms_app/src/presentation/views/transferencias/models/requets_transfer_model.dart';

import 'package:wms_app/src/presentation/views/wms_picking/data/wms_picking_repository.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/submeuelle_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Pick/data/picking_pick_repository.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Pick/models/PickhWithProducts_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Pick/models/response_pick_done_id_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Pick/models/response_pick_model.dart';
import 'package:wms_app/core/bloc/safe_bloc_mixin.dart';

part 'picking_pick_event.dart';
part 'picking_pick_state.dart';

class PickingPickBloc extends Bloc<PickingPickEvent, PickingPickState> with SafeBlocMixin<PickingPickEvent, PickingPickState> {
  PickingPickRepository pickingPickRepository = PickingPickRepository();

  List<ResultPick> listOfPick = [];
  List<ResultPick> listOfPickFiltered = [];

  List<ResultPick> historyPicks = [];
  List<ResultPick> filtersHistoryPicks = [];

  String secuencia = '';
  String placa = '';

  RespondePickDoneId historyPickId = RespondePickDoneId();

  ///listado de pickos por componenetes
  List<ResultPick> listOfPickCompo = [];
  List<ResultPick> listOfPickCompoFiltered = [];

  //*lista de productos
  List<ProductsBatch> filteredProducts = [];
  List<ProductsBatch> listProducts = [];
  List<String> listOfProductsName = [];
  List<Barcodes> listOfBarcodes = [];

  //*lista de muelles
  List<String> muelles = [];
  List<Muelles> submuelles = [];

  Muelles subMuelleSelected = Muelles();

  DataBaseSqlite db = DataBaseSqlite();

  //*conectividad: para el modo offline y el reenvío automático de pendientes
  final NetworkInfo _networkInfo = getIt<NetworkInfo>();
  StreamSubscription<ConnectionStatus>? _networkSubscription;
  bool _isSyncingPending = false;

  //*envíos a Odoo en vuelo (producto, edición, reenvío de pendientes).
  //Validar el pick mientras uno de estos sigue escribiendo sobre el mismo
  //picking hace que Odoo bloquee la validación hasta que el otro termine
  //(el diálogo "Validando informacion..." quedaba abierto casi 2 minutos).
  final Set<Future<void>> _odooWrites = {};

  Future<void> _trackOdooWrite(Future<void> write) {
    _odooWrites.add(write);
    return write.whenComplete(() => _odooWrites.remove(write));
  }

  /// Espera a que terminen los envíos en vuelo antes de validar. Con tope:
  /// cada envío ya tiene su propio timeout de red.
  Future<void> _waitOdooWrites() async {
    if (_odooWrites.isEmpty) return;
    debugPrint('⏳ Esperando ${_odooWrites.length} envío(s) a Odoo en vuelo');
    await Future.wait(_odooWrites.toList())
        .timeout(const Duration(seconds: 30), onTimeout: () => []);
  }

  /// Productos del pick guardados sin enviar a Odoo (is_send_odoo = 0).
  Future<int> _pendingSendCount(int idPick) async {
    final productos = await db.pickProductsRepository.getBatchProducts(idPick);
    return productos.where((p) => p.isSendOdoo == 0).length;
  }

  /// Antes de validar: espera los envíos en vuelo y bloquea si quedan
  /// productos sin enviar (validar así cerraría el pick sin esas cantidades
  /// o generaría backorders de más). Devuelve true si puede continuar.
  Future<bool> _readyToValidate(
    int idPick,
    Emitter<PickingPickState> emit,
  ) async {
    await _waitOdooWrites();
    final pendientes = await _pendingSendCount(idPick);
    if (pendientes == 0) return true;
    emit(PickingOkBlockedPendingSendPick(pendientes));
    //intentamos sincronizar de una vez por si ya hay conexion
    add(SyncPendingProductsPickEvent());
    return false;
  }

  PickWithProducts pickWithProducts = PickWithProducts();
  //*producto en posicion actual
  ProductsBatch currentProduct = ProductsBatch();

  //*controller para la busqueda
  TextEditingController searchController = TextEditingController();
  TextEditingController searchPickController = TextEditingController();
  //*controller para editarProducto
  TextEditingController editProductController = TextEditingController();

  //*lista de novedades
  List<Novedad> novedades = [];
  //*lista de todas las pocisiones de los productos del batchs
  List<String> positionsOrigen = [];
  String oldLocation = ''; //variable para guardar la ultima ubicacion usada
  //*variables para validar
  bool locationIsOk = false;
  bool productIsOk = false;
  bool locationDestIsOk = false;
  bool quantityIsOk = false;

  //variable de apoyo
  bool isSearch = true;
  //*valores de scanvalue

  String scannedValue1 = '';
  String scannedValue2 = '';
  String scannedValue3 = '';
  String scannedValue4 = '';
  String scannedValue5 = '';

  String selectedNovedad = '';

  // //*validaciones de campos del estado de la vista
  bool isLocationOk = true;
  bool isProductOk = true;
  bool isLocationDestOk = true;
  bool isQuantityOk = true;

  //configuracion del usuario //permisos
  UserConfigurationModel configurations = UserConfigurationModel();

  TransferenciasRepository repository = TransferenciasRepository();
  WmsPickingRepository repositoryBatch = WmsPickingRepository();

  dynamic quantitySelected = 0;

  //*indice del producto actual
  int index = 0;

  //*indice del producto actual
  bool _isProcessing = false; // Bandera para controlar el estado del proceso
  bool isProcessing = false; // Bandera para controlar el estado del proceso
  bool viewQuantity = false;

  String currentFilterKey = '';
  bool? ordenPrioridad = false;
  bool? ordenFecha;
  bool? ordenNombre;
  bool? ordenBackorder;
  bool? ordenSecuencia = true;

  bool get tieneFiltroActivo =>
      ordenPrioridad != null ||
      ordenFecha != null ||
      ordenNombre != null ||
      ordenBackorder != null ||
      ordenSecuencia != null;

  void _applySorting() {
    final comparadores = <int Function(ResultPick, ResultPick)>[];

    if (ordenSecuencia != null) {
      comparadores.add((a, b) {
        final sA = a.secuenciaWms?.trim() ?? '';
        final sB = b.secuenciaWms?.trim() ?? '';
        if (sA.isEmpty || sB.isEmpty) {
          return sA.isEmpty ? (sB.isEmpty ? 0 : 1) : -1;
        }
        final nA = num.tryParse(sA);
        final nB = num.tryParse(sB);
        final r = (nA != null && nB != null) ? nA.compareTo(nB) : sA.compareTo(sB);
        return ordenSecuencia! ? r : -r;
      });
    }

    if (ordenPrioridad != null) {
      comparadores.add((a, b) {
        final pA = a.priority ?? '0';
        final pB = b.priority ?? '0';
        return ordenPrioridad! ? pA.compareTo(pB) : pB.compareTo(pA);
      });
    }

    if (ordenFecha != null) {
      comparadores.add((a, b) {
        final dateA = DateTime.tryParse(a.fechaCreacion ?? '') ?? DateTime(1900);
        final dateB = DateTime.tryParse(b.fechaCreacion ?? '') ?? DateTime(1900);
        final r = dateA.compareTo(dateB);
        return ordenFecha! ? r : -r;
      });
    }

    if (ordenNombre != null) {
      comparadores.add((a, b) {
        final nameA = a.name ?? '';
        final nameB = b.name ?? '';
        final r = nameA.toLowerCase().compareTo(nameB.toLowerCase());
        return ordenNombre! ? r : -r;
      });
    }

    if (ordenBackorder != null) {
      comparadores.add((a, b) {
        final hasA = (a.backorderName != null && a.backorderName!.isNotEmpty) ? 1 : 0;
        final hasB = (b.backorderName != null && b.backorderName!.isNotEmpty) ? 1 : 0;
        return ordenBackorder! ? hasA.compareTo(hasB) : hasB.compareTo(hasA);
      });
    }

    if (comparadores.isNotEmpty) {
      listOfPickFiltered.sort((a, b) {
        for (final cmp in comparadores) {
          final res = cmp(a, b);
          if (res != 0) return res;
        }
        return 0;
      });
    }
  }

  //repositorio de inventario

  PickingPickBloc() : super(PickingPickInitial()) {
    on<PickingPickEvent>((event, emit) {});
    on<FetchPickingPickEvent>(_onFetchPickingPickEvent);
    on<FetchPickingPickFromDBEvent>(_onFetchPickingPickFromDBEvent);
    //*evento para obtener todas las novedades
    on<LoadAllNovedadesPickEvent>(_onLoadAllNovedadesEvent);
    // //* Cargar los productos de un pick desde SQLite
    on<FetchPickWithProductsEvent>(
      _onFetchPickWithProductsEvent,
      transformer: sequential(),
    );
    //*evento para obtener los barcodes de un producto por paquete
    on<FetchBarcodesProductEvent>(_onFetchBarcodesProductEvent);
    //*evento para cargaar la informacion del pick
    on<LoadDataInfoEvent>(_onLoadDataInfoEvent);
    //*evento para obtener la configuracion del usuario
    on<LoadConfigurationsUser>(_onLoadConfigurationsUserEvent);
    //*obtener todos los pick desde el historial de odoo
    on<LoadHistoryPickEvent>(_onLoadHistoryPickEvent);

    //todo escanear producto
    //*cambiar el estado de las variables
    on<ChangeLocationIsOkEvent>(_onChangeLocationIsOkEvent);
    on<ChangeLocationDestIsOkEvent>(_onChangeLocationDestIsOkEvent);
    on<ChangeProductIsOkEvent>(_onChangeProductIsOkEvent);
    on<ChangeIsOkQuantity>(_onChangeQuantityIsOkEvent);
    //*cambiar el producto actual
    on<ChangeCurrentProduct>(_onChangeCurrentProduct, transformer: droppable());

    on<SelectNovedadEvent>(_onSelectNovedadEvent);

    on<ValidateFieldsEvent>(_onValidateFields);

    //*evento para cambiar la cantidad seleccionada
    on<ChangeQuantitySeparate>(_onChangeQuantitySelectedEvent);
    on<AddQuantitySeparate>(_onAddQuantitySeparateEvent);

    //*evento para ver la cantidad
    on<ShowQuantityEvent>(_onShowQuantityEvent);

    //*evento para seleccionar un submuelle
    on<SelectedSubMuelleEvent>(_onSelectecSubMuelle);
    //*evento para asignar el submuelle
    on<AssignSubmuelleEvent>(_onAssignSubmuelleEvent);
    //*metodo para establecer un proceso en ejecucion
    on<SetIsProcessingEvent>(_onSetIsProcessingEvent);

    //*evento para dejar pendiente la separacion
    on<ProductPendingEvent>(_onPickingPendingEvent);
    // //* Buscar un producto en un lote en SQLite
    on<SearchProductsPickEvent>(_onSearchBacthEvent);
    // //* Limpiar la búsqueda
    on<ClearSearchProudctsPickEvent>(_onClearSearchEvent);

    //*evento para enviar un producto a odoo
    on<SendProductOdooPickEvent>(
      (e, emit) => _trackOdooWrite(_onSendProductOdooEvent(e, emit)),
    );
    //*evento para enviar un producto a odoo editado
    on<SendProductEditOdooEvent>(
      (e, emit) => _trackOdooWrite(_onSendProductEditOdooEvent(e, emit)),
    );
    //*evento para finalizar la separacion
    on<PickingOkEvent>(_onPickingOkEvent);
    //*evento para editar un producto
    on<LoadProductEditEvent>(_onEditProductEvent);

    //*asignar un usuario a una orden de compra
    on<AssignUserToTransfer>(_onAssignUserToTransfer);

    //* evento para empezar o terminar el tiempo
    on<StartOrStopTimeTransfer>(_onStartOrStopTimeTransfer);

    //*buscar un batch
    on<SearchPickEvent>(_onSearchPickEvent);

    //*metodo para crear barckorder o no
    on<CreateBackOrderOrNot>(_onCreateBackOrder, transformer: droppable());
    //*metodo para cerrar el pick sin validarlo
    on<PickOkEvent>(_onPickOkEvent);

    //*metodo para validar la confirmacion
    on<ValidateConfirmEvent>(_onValidateConfirmEvent, transformer: droppable());
    //evento par aobtener todos los muelles disponibles
    on<FetchMuellesEvent>(_onFetchMuellesEvent, transformer: droppable());

    //*evento para cargar un producto seleccionado
    on<LoadSelectedProductEvent>(_onLoadSelectedProductEvent);

    //*obtener un batch por id del hisorial
    on<LoadHistoryPickIdEvent>(_onLoadHistoryBatchIdEvent);

    //todo picking para componentes
    on<FetchPickingComponentesEvent>(_onFetchPickingComponentesEvent);

    on<FetchPickingComponentesFromDBEvent>(
      _onFetchPickingComponentesFromDBEvent,
    );

    //*obtener todos los pick de componentes desde el historial de odoo
    on<LoadHistoryPickComponentEvent>(_onLoadHistoryPickComponentEvent);
    //*ver imagen del producto
    on<ViewProductImageEvent>(_onViewProductImageEvent);

    on<SortPickListEvent>((event, emit) {
      switch (event.field) {
        case 'priority':
          ordenPrioridad =
              ordenPrioridad == event.ascending ? null : event.ascending;
          break;
        case 'backorder':
          ordenBackorder =
              ordenBackorder == event.ascending ? null : event.ascending;
          break;
        case 'date':
          ordenFecha = ordenFecha == event.ascending ? null : event.ascending;
          break;
        case 'name':
          ordenNombre = ordenNombre == event.ascending ? null : event.ascending;
          break;
        case 'secuencia':
          ordenSecuencia =
              ordenSecuencia == event.ascending ? null : event.ascending;
          break;
      }

      final query = searchPickController.text.trim().toLowerCase();
      if (query.isEmpty) {
        listOfPickFiltered = List.from(listOfPick);
      } else {
        listOfPickFiltered = listOfPick.where((batch) {
          final name = batch.name?.toLowerCase() ?? '';
          final origin = batch.referencia?.toLowerCase() ?? '';
          final proveedor = batch.proveedor?.toLowerCase() ?? '';
          final backorder = batch.backorderName?.toLowerCase() ?? '';
          final zona = batch.zonaEntrega?.toLowerCase() ?? '';
          final placa = batch.placaWms?.toLowerCase() ?? '';
          return name.contains(query) ||
              origin.contains(query) ||
              proveedor.contains(query) ||
              backorder.contains(query) ||
              zona.contains(query) ||
              placa.contains(query);
        }).toList();
      }

      _applySorting();
      emit(PickingPickSuccess(listOfPickFiltered));
    });

    on<ResetSortAndFiltersPickListEvent>((event, emit) {
      ordenPrioridad = null;
      ordenFecha = null;
      ordenNombre = null;
      ordenBackorder = null;
      ordenSecuencia = null;

      final query = searchPickController.text.trim().toLowerCase();
      if (query.isEmpty) {
        listOfPickFiltered = List.from(listOfPick);
      } else {
        listOfPickFiltered = listOfPick.where((batch) {
          final name = batch.name?.toLowerCase() ?? '';
          final origin = batch.referencia?.toLowerCase() ?? '';
          final proveedor = batch.proveedor?.toLowerCase() ?? '';
          final backorder = batch.backorderName?.toLowerCase() ?? '';
          final zona = batch.zonaEntrega?.toLowerCase() ?? '';
          final placa = batch.placaWms?.toLowerCase() ?? '';
          return name.contains(query) ||
              origin.contains(query) ||
              proveedor.contains(query) ||
              backorder.contains(query) ||
              zona.contains(query) ||
              placa.contains(query);
        }).toList();
      }

      emit(PickingPickSuccess(listOfPickFiltered));
    });

    //*evento para reenviar productos guardados sin conexion
    on<SyncPendingProductsPickEvent>(
      (e, emit) => _trackOdooWrite(_onSyncPendingProductsEvent(e, emit)),
    );

    //*al recuperar conexion, reenviamos automaticamente los pendientes
    _networkSubscription = _networkInfo.onStatusChanged.listen((status) {
      if (status == ConnectionStatus.online) {
        add(SyncPendingProductsPickEvent());
      }
    });
  }

  @override
  Future<void> close() {
    _networkSubscription?.cancel();
    return super.close();
  }

  void _onViewProductImageEvent(
    ViewProductImageEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      debugPrint('Obteniendo imagen del producto con ID: ${event.idProduct}');
      emit(ViewProductImageLoading());

      final result = await getIt<GetUrlImagenProducto>()(
          GetUrlImagenProductoParams(productId: event.idProduct));

      result.fold(
        (failure) => emit(ViewProductImageFailure('Imagen no disponible')),
        (url) => emit(ViewProductImageSuccess(url)),
      );
    } catch (e, s) {
      debugPrint('Error en el ViewProductImageEvent: $e, $s');
      emit(ViewProductImageFailure(e.toString()));
    }
  }

  void _onLoadHistoryPickComponentEvent(
    LoadHistoryPickComponentEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      debugPrint('date: ${event.date}');
      emit(PickingLoadingState());

      final response = await pickingPickRepository.resPicksComponentsDone(
        event.isLoadinDialog,
        event.date,
      );

      if (response != null) {
        historyPicks = [];
        filtersHistoryPicks = [];
        historyPicks.addAll(response);
        filtersHistoryPicks.addAll(response);

        emit(LoadHistoryPicksState(listOfBatchs: filtersHistoryPicks));
      } else {
        debugPrint('Error resHistoryBatchs: response is null');
      }
    } catch (e, s) {
      debugPrint('Error LoadHistoryBatchsEvent: $e, $s');
      emit(PickingErrorState(e.toString()));
    }
  }

  void _onLoadHistoryPickEvent(
    LoadHistoryPickEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      debugPrint('date: ${event.date}');
      emit(PickingLoadingState());

      final response = await pickingPickRepository.resPicksDone(
        event.isLoadinDialog,
        event.date,
      );

      if (response != null) {
        historyPicks = [];
        filtersHistoryPicks = [];
        historyPicks.addAll(response);
        filtersHistoryPicks.addAll(response);

        emit(LoadHistoryPicksState(listOfBatchs: filtersHistoryPicks));
      } else {
        debugPrint('Error resHistoryBatchs: response is null');
      }
    } catch (e, s) {
      debugPrint('Error LoadHistoryBatchsEvent: $e, $s');
      emit(PickingErrorState(e.toString()));
    }
  }

  void _onLoadHistoryBatchIdEvent(
    LoadHistoryPickIdEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      emit(PickingLoadingState());

      final response = await pickingPickRepository.getPicksDoneId(
        event.isLoadinDialog,
        event.idPicking,
      );

      if (response != null) {
        historyPickId = RespondePickDoneId();
        historyPickId = response;
        emit(BatchHistoryLoadedState(historyPickId));
      } else {
        debugPrint('Error resHistoryBatchs: response is null');
      }
    } catch (e, s) {
      debugPrint('Error LoadHistoryBatchsEvent: $e, $s');
      emit(BatchsPickingErrorState(e.toString()));
    }
  }

  //metodo para cargar un producto seleccionado
  void _onLoadSelectedProductEvent(
    LoadSelectedProductEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      //limpiamos la busqueda
      add(ClearSearchProudctsPickEvent());
      currentProduct = event.selectedProduct;
      listOfBarcodes.clear();
      debugPrint("🔍 Lista de barcodes limpiada");

      listOfBarcodes = await db.barcodesPackagesRepository.getBarcodesProduct(
        pickWithProducts.pick?.id ?? 0,
        currentProduct.idProduct ?? 0,
        currentProduct.idMove ?? 0,
        "pick",
      );

      emit(LoadSelectedProductState(currentProduct));
    } catch (e, s) {
      debugPrint("❌ Error en _onLoadSelectedProductEvent: $e -> $s");
    }
  }

  //*evento para obtener todos los muelles disponibles
  void _onFetchMuellesEvent(
    FetchMuellesEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      emit(MuellesLoadingState());
      submuelles.clear();
      final response = await repositoryBatch.getmuelles(false);
      if (response != null) {
        // Filtramos los muelles
        submuelles = response
            .where(
              (muelle) => muelle.locationId == pickWithProducts.pick?.muelleId,
            )
            .toList();

        debugPrint("submuelles: ${submuelles.length}");
        emit(MuellesLoadedState(listOfMuelles: submuelles));
      } else {
        emit(MuellesErrorState('No se encontraron muelles'));
      }
    } catch (e, s) {
      emit(MuellesErrorState('Error al cargar los muelles'));
      debugPrint("❌ Error en __onLoadAllNovedadesEvent: $e, $s");
    }
  }

  void _onValidateConfirmEvent(
    ValidateConfirmEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      emit(ValidateConfirmLoading());
      if (!await _readyToValidate(event.idPick, emit)) return;
      final response = await repository.confirmationValidate(
        event.idPick,
        event.isBackOrder,
        event.isLoadinDialog,
      );

      if (response.result?.code == 200) {
        add(
          PickingOkEvent(
            pickWithProducts.pick?.id ?? 0,
            currentProduct.idProduct ?? 0,
          ),
        );
        add(FetchPickingPickEvent(false));
        emit(
          ValidateConfirmSuccess(event.isBackOrder, response.result?.msg ?? ""),
        );
      } else {
        emit(ValidateConfirmFailure(response.result?.msg ?? ''));
      }
    } catch (e, s) {
      emit(ValidateConfirmFailure('Error al validar la confirmacion'));
      debugPrint('Error en el _onValidateConfirmEvent: $e, $s');
    }
  }

  void _onFetchPickingComponentesEvent(
    FetchPickingComponentesEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    emit(PickingPickCompoLoading());
    try {
      // Aquí llamas a tu repositorio para obtener los datos
      final result = await pickingPickRepository.resPickingComponentes(
        event.isLoadinDialog,
      );

      // El backend responde HTTP 200 con result.code == 400 y un msg de negocio
      // (p.ej. "El usuario no tiene zonas asignadas"). Antes se trataba como
      // lista vacía y el motivo se perdía; ahora lo surface como error.
      if (result.code == 400) {
        emit(PickingPickCompoError(
            result.msg ?? 'No se pudieron cargar los componentes.'));
        return;
      }

      listOfPickCompo = [];
      listOfPickCompoFiltered = [];

      if ((result.updateVersion ?? false) == true) {
        emit(NeedUpdateVersionState());
      }

      if (result.result?.isNotEmpty == true) {
        await db.pickRepository.insertAllPickingPicks(
          result.result!,
          'pick-componentes',
        );

        // Convertir el mapa en una lista de productos únicos con cantidades sumadas
        final productsIterable = _extractAllProducts(
          result.result!,
        ).toList(growable: false);

        final sentProductsIterable = _getAllSentProducts(
          result.result!,
        ).toList(growable: false);

        final allBarcodes = _extractAllBarcodes(
          result.result!,
        ).toList(growable: false);

        debugPrint('productsToInsert: ${productsIterable.length}');
        debugPrint('sentProductsIterable: ${sentProductsIterable.length}');
        debugPrint('allBarcodes: ${allBarcodes.length}');

        // Enviar la lista agrupada a insertBatchProducts
        await db.pickProductsRepository.insertPickProducts(
          productsIterable,
          'pick-componentes',
        );
        await db.pickProductsRepository.insertPickProducts(
          sentProductsIterable,
          'pick-componentes',
        );

        if (allBarcodes.isNotEmpty) {
          // Enviar la lista agrupada a insertBarcodesPackageProduct
          await DataBaseSqlite().barcodesPackagesRepository
              .insertOrUpdateBarcodes(allBarcodes, 'pick-componentes');
        }

        add(FetchPickingComponentesFromDBEvent(true));
        emit(PickingPickCompoLoaded(result.result!));
        return;
      } else {
        emit(PickingPickCompoLoaded([]));
        return;
      }
    } catch (e) {
      emit(PickingPickCompoError(e.toString()));
    }
  }

  void _onFetchPickingComponentesFromDBEvent(
    FetchPickingComponentesFromDBEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    emit(PickingPickCompoBDLoading());
    try {
      // Aquí llamas a tu repositorio para obtener los datos
      final result = await db.pickRepository.getAllPickingPicks(
        'pick-componentes',
      );
      listOfPickCompo = [];

      if (result.isNotEmpty) {
        listOfPickCompo = result;
        listOfPickCompoFiltered = result;
        emit(PickingPickCompoLoadedBD(listOfPickCompoFiltered));
        return;
      }
      emit(PickingPickCompoLoadedBD([]));
    } catch (e) {
      emit(PickingPickCompoError(e.toString()));
    }
  }

  void _onCreateBackOrder(
    CreateBackOrderOrNot event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      emit(CreateBackOrderOrNotLoading());
      if (!await _readyToValidate(event.idPick, emit)) return;

      debugPrint('Crear backorder: ${event.isBackOrder}');
      debugPrint('idPick: ${event.idPick}');

      final response = await repository.validateTransfer(
        event.idPick,
        event.isBackOrder,
        false,
      );

      if (response.result?.code == 200) {
        add(StartOrStopTimeTransfer(event.idPick, 'end_time_transfer'));

        if (event.isExternalProduct == true) {
          add(LoadHistoryPickIdEvent(false, event.idPick));
        } else {
          add(ValidateFieldsEvent(field: "locationDest", isOk: true));
          add(
            ChangeLocationDestIsOkEvent(
              true,
              currentProduct.idProduct ?? 0,
              pickWithProducts.pick?.id ?? 0,
              currentProduct.idMove ?? 0,
            ),
          );
          isSearch = true;
          add(
            PickingOkEvent(
              pickWithProducts.pick?.id ?? 0,
              currentProduct.idProduct ?? 0,
            ),
          );
          await _quitarPickCerrado(event.idPick);
        }
        emit(
          CreateBackOrderOrNotSuccess(
            event.isBackOrder,
            response.result?.msg ?? "",
          ),
        );
      } else {
        emit(
          CreateBackOrderOrNotFailure(
            response.result?.msg ?? '',
            event.isBackOrder,
          ),
        );
      }
    } catch (e, s) {
      emit(
        CreateBackOrderOrNotFailure(
          'Error al crear la backorder',
          event.isBackOrder,
        ),
      );
      debugPrint('Error en el _onCreateBackOrder: $e, $s');
    }
  }

  /// Saca el pick cerrado de la BD local y de las listas en memoria (pick y
  /// componentes) y recarga el listado de su tipo. Sin esto, un PC cerrado
  /// seguía apareciendo en la lista de componentes: solo se limpiaba el
  /// listado de pick. Componentes se recarga desde BD (ya sin el pick) para
  /// no depender de la red al volver a la lista.
  Future<void> _quitarPickCerrado(int idPick) async {
    final esComponentes = pickWithProducts.pick?.typePick != 'pick';
    await db.pickRepository.deletePickById(idPick);
    listOfPick.removeWhere((pick) => pick.id == idPick);
    listOfPickFiltered.removeWhere((pick) => pick.id == idPick);
    listOfPickCompo.removeWhere((pick) => pick.id == idPick);
    listOfPickCompoFiltered.removeWhere((pick) => pick.id == idPick);
    add(esComponentes
        ? FetchPickingComponentesFromDBEvent(false)
        : FetchPickingPickEvent(false));
  }

  void _onPickOkEvent(PickOkEvent event, Emitter<PickingPickState> emit) async {
    try {
      emit(CreateBackOrderOrNotLoading());

      //bloqueamos el cierre del pick si hay productos pendientes de envio
      //(guardados sin conexion con is_send_odoo = 0). No cerramos ni navegamos.
      if (!await _readyToValidate(event.idPick, emit)) return;

      add(StartOrStopTimeTransfer(event.idPick, 'end_time_transfer'));

      add(ValidateFieldsEvent(field: "locationDest", isOk: true));
      add(
        ChangeLocationDestIsOkEvent(
          true,
          currentProduct.idProduct ?? 0,
          pickWithProducts.pick?.id ?? 0,
          currentProduct.idMove ?? 0,
        ),
      );
      isSearch = true;

      add(
        PickingOkEvent(
          pickWithProducts.pick?.id ?? 0,
          currentProduct.idProduct ?? 0,
        ),
      );
      await _quitarPickCerrado(event.idPick);

      emit(PickOkEventSuccess('Pick cerrado correctamente'));
    } catch (e, s) {
      emit(CreateBackOrderOrNotFailure('Error al crear la backorder', false));
      debugPrint('Error en el _onCreateBackOrder: $e, $s');
    }
  }

  void _onSearchPickEvent(
    SearchPickEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      final query = event.query.toLowerCase();

      if (query.isEmpty) {
        if (event.isComponentes) {
          // ✅ Cuando el query está vacío y es de componentes, se muestra todo el listado de componentes
          listOfPickCompoFiltered = [];
          listOfPickCompoFiltered = listOfPickCompo;
        } else {
          // ✅ Cuando el query está vacío y NO es de componentes, se muestra todo el listado de pick
          filtersHistoryPicks = [];
          filtersHistoryPicks = historyPicks;
          listOfPickFiltered = [];
          listOfPickFiltered = List.from(listOfPick);
          _applySorting();
        }
      } else {
        if (event.isComponentes) {
          // Lógica de búsqueda para la lista de componentes
          listOfPickCompoFiltered = listOfPickCompo.where((batch) {
            final name = batch.name?.toLowerCase() ?? '';
            final origin = batch.origin?.toLowerCase() ?? '';
            final proveedor = batch.proveedor?.toLowerCase() ?? '';
            final backorder = batch.backorderName?.toLowerCase() ?? '';
            return name.contains(query) ||
                origin.contains(query) ||
                proveedor.contains(query) ||
                backorder.contains(query);
          }).toList();
        } else {
          // Lógica de búsqueda para la lista de pick
          listOfPickFiltered = listOfPick.where((batch) {
            final name = batch.name?.toLowerCase() ?? '';
            final origin = batch.origin?.toLowerCase() ?? '';
            final proveedor = batch.proveedor?.toLowerCase() ?? '';
            final backorder = batch.backorderName?.toLowerCase() ?? '';
            final zona = batch.zonaEntrega?.toLowerCase() ?? '';
            final placa = batch.placaWms?.toLowerCase() ?? '';
            return name.contains(query) ||
                origin.contains(query) ||
                proveedor.contains(query) ||
                backorder.contains(query) ||
                zona.contains(query) ||
                placa.contains(query);
          }).toList();
          _applySorting();

          filtersHistoryPicks = historyPicks.where((batch) {
            final name = batch.name?.toLowerCase() ?? '';
            final origin = batch.referencia?.toLowerCase() ?? '';
            final proveedor = batch.proveedor?.toLowerCase() ?? '';
            final backorder = batch.backorderName?.toLowerCase() ?? '';
            final zona = batch.zonaEntrega?.toLowerCase() ?? '';
            return name.contains(query) ||
                origin.contains(query) ||
                proveedor.contains(query) ||
                backorder.contains(query) ||
                zona.contains(query);
          }).toList();
        }
      }

      emit(LoadSearchPickingState());
    } catch (e, s) {
      debugPrint('Error en _onSearchPickEvent: $e, $s');
    }
  }

  //metodo para empezar o terminar el tiempo
  void _onStartOrStopTimeTransfer(
    StartOrStopTimeTransfer event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      final time = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());
      debugPrint("time : $time");

      if (event.value == "start_time_transfer") {
        await db.pickRepository.setFieldTablePick(
          event.id,
          "start_time_transfer",
          time,
        );
        await db.pickRepository.setFieldTablePick(event.id, "is_selected", 1);
      } else if (event.value == "end_time_transfer") {
        await db.pickRepository.setFieldTablePick(
          event.id,
          "end_time_transfer",
          time,
        );
      }
      //hacemos la peticion de mandar el tiempo
      final response = await repository.sendTime(
        event.id,
        event.value,
        time,
        false,
      );

      if (response) {
        emit(StartOrStopTimeTransferSuccess(event.value));
      } else {
        emit(StartOrStopTimeTransferFailure('Error al enviar el tiempo'));
      }
    } catch (e, s) {
      debugPrint('Error en el _onStartOrStopTimeOrder: $e, $s');
    }
  }

  //*metodo para obtener los permisos del usuario
  void _onAssignUserToTransfer(
    AssignUserToTransfer event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      int userId = await PrefUtils.getUserId();
      String nameUser = await PrefUtils.getUserName();

      emit(AssignUserToPickLoading());
      final response = await repository.assignUserToTransfer(
        false,
        userId,
        event.id,
      );

      if (response) {
        //actualizamos la tabla entrada:
        await db.pickRepository.setFieldTablePick(
          event.id,
          "responsable_id",
          userId,
        );

        await db.pickRepository.setFieldTablePick(
          event.id,
          "responsable",
          nameUser,
        );
        await db.pickRepository.setFieldTablePick(event.id, "is_selected", 1);

        add(StartOrStopTimeTransfer(event.id, "start_time_transfer"));

        emit(AssignUserToPickSuccess(event.id));
      } else {
        emit(
          AssignUserToPickError(
            "La recepción ya tiene un responsable asignado",
          ),
        );
      }
    } catch (e, s) {
      emit(AssignUserToPickError('Error al asignar el usuario'));
      debugPrint('Error en el _onAssignUserToOrder: $e, $s');
    }
  }

  //*evento para editar un producto
  void _onEditProductEvent(
    LoadProductEditEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      final response = await db.pickProductsRepository.getPickWithProducts(
        pickWithProducts.pick?.id ?? 0,
      );
      if (response?.products?.isEmpty == true) {
        emit(ProductEditError('Error al enviar el producto'));
        return;
      }
      final List<ProductsBatch> products = response!.products!
          .where(
            (product) =>
                product.quantitySeparate != product.quantity ||
                product.isSendOdoo == 0,
          )
          .toList();
      // Lista completa actualizada: calcularUnidadesSeparadas() (porcentaje
      // del detalle) suma sobre pickWithProducts.products, no sobre
      // filteredProducts; sin esto quedaba con las cantidades anteriores a
      // la edición.
      pickWithProducts.products = response.products;
      filteredProducts.clear();
      filteredProducts.addAll(products);
      emit(
        LoadProductsBatchSuccesStateBD(listOfProductsBatch: filteredProducts),
      );
    } catch (e, s) {
      debugPrint("❌ Error en el _onEditProductEvent: $e -> $s");
    }
  }

  ///* evento para finalizar la separacion
  void _onPickingOkEvent(
    PickingOkEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      emit(PickingOkLoading());

      //bloqueamos el cierre del pick si hay productos pendientes de envio
      //(guardados sin conexion con is_send_odoo = 0)
      final products =
          await db.pickProductsRepository.getBatchProducts(event.batchId);
      final pendientes = products.where((p) => p.isSendOdoo == 0).length;
      if (pendientes > 0) {
        emit(PickingOkBlockedPendingSendPick(pendientes));
        //intentamos sincronizar de una vez por si ya hay conexion
        add(SyncPendingProductsPickEvent());
        return;
      }

      await db.pickRepository.setFieldTablePick(
        event.batchId,
        'is_separate',
        1,
      );

      emit(PickingOkState());
    } catch (e, s) {
      emit(PickingOkError());
      debugPrint("❌ Error en PickingOkEvent $e -> $s");
    }
  }

  //*evento para reenviar los productos guardados sin conexion (is_send_odoo = 0)
  Future<void> _onSyncPendingProductsEvent(
    SyncPendingProductsPickEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    if (_isSyncingPending) return;
    _isSyncingPending = true;
    try {
      if (!await _networkInfo.isConnected) return;

      //todos los productos pendientes, sin importar el pick:
      //cubre pendientes de varios picks acumulados sin conexion
      final products = await db.pickProductsRepository.getProducts();
      final pendientes = products.where((p) => p.isSendOdoo == 0).toList();
      if (pendientes.isEmpty) return;

      debugPrint(
          "📡 Sincronizando ${pendientes.length} producto(s) pendiente(s)");
      emit(SyncPendingProductsPickLoading());

      int enviados = 0;
      for (final product in pendientes) {
        final ok = await _sendPendingProductToOdoo(product);
        if (ok) enviados++;
        debugPrint(
            "📡 Pendiente ${product.idProduct} (pick ${product.batchId}): ${ok ? 'enviado ✅' : 'falló ❌'}");
      }

      emit(SyncPendingProductsPickSuccess(enviados, pendientes.length));
    } catch (e, s) {
      debugPrint("❌ Error en SyncPendingProductsPickEvent $e -> $s");
    } finally {
      _isSyncingPending = false;
    }
  }

  //* reenvía un producto pendiente a odoo (mismo request que _onSendProductOdooEvent)
  Future<bool> _sendPendingProductToOdoo(ProductsBatch product) async {
    try {
      final userid = await PrefUtils.getUserId();
      final String fechaFormateada = formatoFecha(DateTime.now());

      final response = await repository.sendProductTransferPick(
        TransferRequest(
          idTransferencia: product.batchId ?? 0,
          listItems: [
            ListItem(
              idMove: product.idMove ?? 0,
              idProducto: product.idProduct ?? 0,
              idLote: product.loteId ?? 0,
              idUbicacionDestino: product.muelleId ?? 0,
              cantidadEnviada: await _cantidadPermitida(
                product.batchId ?? 0,
                product.quantitySeparate,
                product.quantity,
              ),
              idOperario: userid,
              timeLine: product.timeSeparate == null
                  ? 30.0
                  : product.timeSeparate.toDouble(),
              fechaTransaccion:
                  product.fechaTransaccion == "" || product.fechaTransaccion == null
                      ? fechaFormateada
                      : product.fechaTransaccion ?? "",
              observacion: product.observation == ""
                  ? 'Sin novedad'
                  : product.observation ?? 'Sin novedad',
              dividida: false,
            ),
          ],
        ),
        false,
      );

      final msg = response.result?.msg ?? '';
      if (response.result?.code == 200 ||
          msg.contains('ya fue procesada anteriormente')) {
        await db.pickProductsRepository.setFieldTablePickProducts(
          product.batchId ?? 0,
          product.idProduct ?? 0,
          'is_send_odoo',
          1,
          product.idMove ?? 0,
        );
        return true;
      }
      return false;
    } catch (e, s) {
      debugPrint("❌ Error en _sendPendingProductToOdoo $e -> $s");
      return false;
    }
  }

  //*evento para enviar un producto a odoo editado
  Future<void> _onSendProductEditOdooEvent(
    SendProductEditOdooEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      emit(LoadingSendProductEdit());
      // bool responseEdit = await sendProuctEditOdoo(
      //   event.product,
      //   event.cantidad,
      // );

      final product = await db.pickProductsRepository.getProductPick(
        event.product.batchId ?? 0,
        event.product.idProduct ?? 0,
        event.product.idMove ?? 0,
      );

      //todo: tiempor por batch
      // Calcular la diferencia
      // Obtener la diferencia en segundos
      final userid = await PrefUtils.getUserId();

      //asignamos timepo total si esta en null
      if (product?.timeSeparate == null) {
        await db.setFieldTableBatchProducts(
          event.product.batchId ?? 0,
          event.product.idProduct ?? 0,
          'time_separate',
          30,
          event.product.idMove ?? 0,
          'pick',
        );
      }

      DateTime fechaTransaccion = DateTime.now();
      String fechaFormateada = formatoFecha(fechaTransaccion);

      final response = await repository.sendProductTransferPick(
        TransferRequest(
          idTransferencia: currentProduct.batchId ?? 0,
          listItems: [
            ListItem(
              idMove: product?.idMove ?? 0,
              idProducto: product?.idProduct ?? 0,
              idLote: product?.loteId ?? event.product.loteId ?? 0,
              idUbicacionDestino: product?.muelleId ?? 0,
              cantidadEnviada: await _cantidadPermitida(
                event.product.batchId ?? 0,
                event.cantidad,
                product?.quantity ?? event.product.quantity,
              ),
              idOperario: userid,
              timeLine: product?.timeSeparate == null
                  ? 30.0
                  : product?.timeSeparate.toDouble(),
              fechaTransaccion: product?.fechaTransaccion ?? fechaFormateada,
              observacion: (event.cantidad == product?.quantity)
                  ? 'Sin novedad'
                  : product?.observation == "Sin novedad"
                  ? 'Sin novedad'
                  : product?.observation ?? 'Sin novedad',
              dividida: false,
            ),
          ],
        ),
        false,
      );

      if (response.result?.code == 200) {
        //recorremos todos los resultados de la respuesta
        for (var resultProduct in response.result!.result!) {
          await db.pickProductsRepository.setFieldTablePickProducts(
            resultProduct.idTransferencia ?? 0,
            resultProduct.idProduct ?? 0,
            'is_send_odoo',
            1,
            resultProduct.idMove ?? 0,
          );
        }
       
        emit(ProductEditOk());
      } else {
        //elementos que no se pudieron enviar a odoo
        await db.setFieldTableBatchProducts(
          product?.batchId ?? 0,
          product?.idProduct ?? 0,
          'is_send_odoo',
          0,
          product?.idMove ?? 0,
          'pick',
        );
        emit(
          ProductEditError(
            response.result?.msg ?? 'Error al enviar el producto',
          ),
        );
      }

      // if (responseEdit) {
      //   final response = await db.pickProductsRepository
      //       .getPickWithProducts(pickWithProducts.pick?.id ?? 0);
      //   final List<ProductsBatch> products = response!.products!
      //       .where((product) => product.quantitySeparate != product.quantity)
      //       .toList();
      //   pickWithProducts.products = response.products;
      //   filteredProducts.clear();
      //   filteredProducts.addAll(products);
      //   emit(ProductEditOk());
      // } else {
      //   emit(ProductEditError());
      // }
    } catch (e, s) {
      debugPrint("❌ Error en el SendProductEditOdooEvent :$e->$s");
      emit(ProductEditError('Error al enviar el producto'));
    }
  }

  // Future<bool> sendProuctEditOdoo(
  //   ProductsBatch productEdit,
  //   dynamic cantidad,
  // ) async {
  //   //traemos un producto de la base de datos  ya anteriormente guardado
  //   final product = await db.pickProductsRepository.getProductPick(
  //       productEdit.batchId ?? 0,
  //       productEdit.idProduct ?? 0,
  //       productEdit.idMove ?? 0);

  //   //todo: tiempor por batch
  //   // Calcular la diferencia
  //   // Obtener la diferencia en segundos
  //   final userid = await PrefUtils.getUserId();

  //   //asignamos timepo total si esta en null
  //   if (product?.timeSeparate == null) {
  //     await db.setFieldTableBatchProducts(
  //         productEdit.batchId ?? 0,
  //         productEdit.idProduct ?? 0,
  //         'time_separate',
  //         30,
  //         productEdit.idMove ?? 0,
  //         'pick');
  //   }

  //   DateTime fechaTransaccion = DateTime.now();
  //   String fechaFormateada = formatoFecha(fechaTransaccion);

  //   final response = await repository.sendProductTransferPick(
  //     TransferRequest(
  //       idTransferencia: currentProduct.batchId ?? 0,
  //       listItems: [
  //         ListItem(
  //           idMove: product?.idMove ?? 0,
  //           idProducto: product?.idProduct ?? 0,
  //           // idLote: product?.loteId ?? 0,
  //           idLote: 0,
  //           idUbicacionDestino: product?.muelleId ?? 0,
  //           cantidadEnviada: cantidad,
  //           idOperario: userid,
  //           timeLine: product?.timeSeparate == null
  //               ? 30.0
  //               : product?.timeSeparate.toDouble(),
  //           fechaTransaccion: product?.fechaTransaccion ?? fechaFormateada,
  //           observacion: (cantidad == product?.quantity)
  //               ? 'Sin novedad'
  //               : product?.observation == ""
  //                   ? 'Sin novedad'
  //                   : product?.observation ?? '',
  //           dividida: false,
  //         ),
  //       ],
  //     ),
  //     false,
  //   );

  //   if (response.result?.code == 200) {
  //     //recorremos todos los resultados de la respuesta
  //     for (var resultProduct in response.result!.result!) {
  //       await db.pickProductsRepository.setFieldTablePickProducts(
  //         resultProduct.idTransferencia ?? 0,
  //         resultProduct.idProduct ?? 0,
  //         'is_send_odoo',
  //         1,
  //         resultProduct.idMove ?? 0,
  //       );
  //     }

  //     return true;
  //   } else {
  //     //elementos que no se pudieron enviar a odoo
  //     await db.setFieldTableBatchProducts(
  //       product?.batchId ?? 0,
  //       product?.idProduct ?? 0,
  //       'is_send_odoo',
  //       0,
  //       product?.idMove ?? 0,
  //       'pick',
  //     );
  //     return false;
  //   }
  // }

  Future<void> _onSendProductOdooEvent(
    SendProductOdooPickEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    if (_isProcessing) {
      // Si ya está en proceso, no ejecutamos nada
      return;
    }
    final userid = await PrefUtils.getUserId();

    try {
      _isProcessing = true; // Activar la bandera para evitar duplicados
      emit(SendProductPickOdooLoading());

      DateTime dateTimeActuality = DateTime.parse(DateTime.now().toString());
      double secondsDifference = 0.0;

      try {
        // Calcular la diferencia en segundos
        Duration difference = dateTimeActuality.difference(DateTime.now());
        secondsDifference = difference.inMilliseconds / 1000.0;
        debugPrint("Diferencia en segundos: $secondsDifference");
      } catch (e) {
        debugPrint("❌ Error al parsear la fecha: $e");
      }

      DateTime fechaTransaccion = DateTime.now();
      String fechaFormateada = formatoFecha(fechaTransaccion);

      debugPrint('Enviando producto a Odoo: ${event.product.toMap()}');

      // --- VALIDACIÓN DE CONEXIÓN (modo offline) ---
      // Sin conexión: el proceso local ya quedó completo (is_separate = 1,
      // quantity_separate intacta). Marcamos is_send_odoo = 0 para que el
      // producto quede pendiente y se reenvíe al recuperar la conexión.
      if (!await _networkInfo.isConnected) {
        await db.pickProductsRepository.setFieldTablePickProducts(
          event.product.batchId ?? 0,
          event.product.idProduct ?? 0,
          'is_send_odoo',
          0,
          event.product.idMove ?? 0,
        );

        //refrescamos la lista local para reflejar el producto separado
        final localResponse = await db.pickProductsRepository
            .getPickWithProducts(pickWithProducts.pick?.id ?? 0);
        if (localResponse != null) {
          pickWithProducts.products = localResponse.products;
          filteredProducts.clear();
          filteredProducts.addAll(localResponse.products!);
        }

        emit(SendProductPickOdooSuccess());
        _isProcessing = false;
        return;
      }

      final response = await repository.sendProductTransferPick(
        TransferRequest(
          idTransferencia: currentProduct.batchId ?? 0,
          listItems: [
            ListItem(
              idMove: event.product.idMove ?? 0,
              idProducto: event.product.idProduct ?? 0,
              idLote: event.product.loteId ?? 0,
              idUbicacionDestino: event.product.muelleId ?? 0,
              cantidadEnviada: await _cantidadPermitida(
                event.product.batchId ?? 0,
                event.product.quantitySeparate,
                event.product.quantity,
              ),
              idOperario: userid,
              timeLine: event.product.timeSeparate == null
                  ? 30.0
                  : event.product.timeSeparate.toDouble(),
              fechaTransaccion:
                  event.product.fechaTransaccion == "" ||
                      event.product.fechaTransaccion == null
                  ? fechaFormateada
                  : event.product.fechaTransaccion ?? "",
              observacion: event.product.observation == ""
                  ? 'Sin novedad'
                  : event.product.observation ?? "",
              dividida: false,
            ),
          ],
        ),
        false,
      );

      if (response.result?.code == 200) {
        // Recorrer todos los resultados de la respuesta
        await db.pickProductsRepository.setFieldTablePickProducts(
          event.product.batchId ?? 0,
          event.product.idProduct ?? 0,
          'is_send_odoo',
          1,
          event.product.idMove ?? 0,
        );

        final response = await db.pickProductsRepository.getPickWithProducts(
          pickWithProducts.pick?.id ?? 0,
        );

        debugPrint('isEdit: ${event.isEdit}');

        final List<ProductsBatch> products = event.isEdit
            ? response!.products!
                  .where(
                    (product) =>
                        product.quantitySeparate != product.quantity ||
                        product.isSendOdoo == 0,
                  )
                  .toList()
            : response!.products!;

        pickWithProducts.products = response.products;
        filteredProducts.clear();
        filteredProducts.addAll(products);

        emit(SendProductPickOdooSuccess());
      } else {
        //validamos si es el error que dice que la linea ya fue enviada entonces pasamos todo como enviado

        if (response.result?.msg?.contains('ya fue procesada anteriormente') ??
            false) {
          // Si la línea ya fue procesada, la marcamos como enviada
          await db.setFieldTableBatchProducts(
            event.product.batchId ?? 0,
            event.product.idProduct ?? 0,
            'is_send_odoo',
            1,
            event.product.idMove ?? 0,
            'pick',
          );

          //actualizamos la lista de productos

          add(FetchPickWithProductsEvent(pickWithProducts.pick?.id ?? 0));
          emit(SendProductPickOdooSuccess());
          return;
        }

        // Elementos que no se pudieron enviar a Odoo
        await db.setFieldTableBatchProducts(
          event.product.batchId ?? 0,
          event.product.idProduct ?? 0,
          'is_send_odoo',
          0,
          event.product.idMove ?? 0,
          'pick',
        );

        DateTime fechaTransaccion = DateTime.now();
        String fechaFormateada = formatoFecha(fechaTransaccion);

        emit(
          SendProductPickOdooError(
            response.result?.msg ?? 'Error al enviar el producto',
            // TransferRequest(
            //   idTransferencia: currentProduct.batchId ?? 0,
            //   listItems: [
            //     ListItem(
            //       idMove: event.product.idMove ?? 0,
            //       idProducto: event.product.idProduct ?? 0,
            //       idLote: event.product.loteId ?? 0,
            //       idUbicacionDestino: event.product.muelleId ?? 0,
            //       cantidadEnviada: event.product.quantitySeparate ?? 0,
            //       idOperario: userid,
            //       timeLine: event.product.timeSeparate == null
            //           ? 30.0
            //           : event.product.timeSeparate.toDouble(),
            //       fechaTransaccion: event.product.fechaTransaccion == "" ||
            //               event.product.fechaTransaccion == null
            //           ? fechaFormateada
            //           : event.product.fechaTransaccion ?? "",
            //       observacion: event.product.observation ?? 'Sin novedad',
            //       dividida: false,
            //     ),
            //   ],
            // ),
          ),
        );
      }
    } catch (e, s) {
      DateTime fechaTransaccion = DateTime.now();
      String fechaFormateada = formatoFecha(fechaTransaccion);
      emit(
        SendProductPickOdooError(
          s.toString(),
          // TransferRequest(
          //   idTransferencia: currentProduct.batchId ?? 0,
          //   listItems: [
          //     ListItem(
          //       idMove: event.product.idMove ?? 0,
          //       idProducto: event.product.idProduct ?? 0,
          //       idLote: event.product.loteId ?? 0,
          //       idUbicacionDestino: event.product.muelleId ?? 0,
          //       cantidadEnviada: event.product.quantitySeparate ?? 0,
          //       idOperario: userid,
          //       timeLine: event.product.timeSeparate == null
          //           ? 30.0
          //           : event.product.timeSeparate.toDouble(),
          //       fechaTransaccion: event.product.fechaTransaccion == "" ||
          //               event.product.fechaTransaccion == null
          //           ? fechaFormateada
          //           : event.product.fechaTransaccion ?? "",
          //       observacion: event.product.observation ?? 'Sin novedad',
          //       dividida: false,
          //     ),
          //   ],
          // ),
        ),
      );
      debugPrint("❌ Error en el SendProductOdooEvent: $e ->$s");
    } finally {
      _isProcessing =
          false; // Resetear la bandera una vez que el proceso termine
    }
  }

  void _onClearSearchEvent(
    ClearSearchProudctsPickEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      searchController.clear();
      filteredProducts.clear();
      filteredProducts.addAll(pickWithProducts.products!);
      await sortProductsByLocationId();
      emit(LoadProductsPickSuccesState(listOfProductsBatch: filteredProducts));
    } catch (e, s) {
      debugPrint("❌ Error en el ClearSearchProudctsBatchEvent $e ->$s");
    }
  }

  void _onSearchBacthEvent(
    SearchProductsPickEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    final query = event.query.toLowerCase();

    if (query.isEmpty) {
      filteredProducts.clear();
      filteredProducts = pickWithProducts
          .products!; // Si la búsqueda está vacía, mostrar todos los productos
      await sortProductsByLocationId();
    } else {
      filteredProducts = pickWithProducts.products!.where((batch) {
        final queryLower = query
            .toLowerCase(); // Normalizar el query una sola vez
        // Se normalizan todos los campos a buscar
        final productId = batch.productId?.toLowerCase() ?? '';
        final barcode = batch.barcode?.toLowerCase() ?? '';
        final productCode = batch.productCode?.toLowerCase() ?? '';
        final location = batch.locationId?.toLowerCase() ?? '';
        final origin =
            batch.origin?.toLowerCase() ??
            ''; // Se obtiene el valor del campo origin

        // 🔎 ¡Depura aquí!
        // Imprime el valor de origin para verificar su contenido
        debugPrint('🔎 Verificando producto con origen: "$origin"');
        debugPrint('🔎 El filtro busca: "$queryLower"');

        // Realizar la búsqueda usando el operador OR
        return productId.contains(queryLower) ||
            barcode.contains(queryLower) ||
            location.contains(queryLower) ||
            productCode.contains(queryLower) ||
            origin.contains(queryLower); // El filtro para origin
      }).toList();
    }
    emit(
      LoadProductsPickSuccesState(listOfProductsBatch: filteredProducts),
    ); // Emitir la lista filtrada
  }

  //*evento para dejar pendiente la separacion
  void _onPickingPendingEvent(
    ProductPendingEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      emit(ProductPendingLoading());
      if (filteredProducts.isEmpty) {
        return;
      }
      //cambiamos el estado del producto a pendiente
      await db.pickProductsRepository.setFieldTablePickProducts(
        pickWithProducts.pick?.id ?? 0,
        event.product.idProduct ?? 0,
        'is_pending',
        1,
        event.product.idMove ?? 0,
      );

      //deseleccionamos el producto actual
      if (event.product.productIsOk == 1) {
        await db.pickProductsRepository.setFieldTablePickProducts(
          pickWithProducts.pick?.id ?? 0,
          event.product.idProduct ?? 0,
          'product_is_ok',
          0,
          event.product.idMove ?? 0,
        );
      }

      //marcamos el producto con la ubicacion no leida
      await db.pickProductsRepository.setFieldTablePickProducts(
        pickWithProducts.pick?.id ?? 0,
        event.product.idProduct ?? 0,
        'is_location_is_ok',
        0,
        event.product.idMove ?? 0,
      );

      //marcamos el producto como no leido
      await db.pickProductsRepository.setFieldTablePickProducts(
        pickWithProducts.pick?.id ?? 0,
        event.product.idProduct ?? 0,
        'is_quantity_is_ok',
        0,
        event.product.idMove ?? 0,
      );
      //product_is_ok
      await db.pickProductsRepository.setFieldTablePickProducts(
        pickWithProducts.pick?.id ?? 0,
        event.product.idProduct ?? 0,
        'product_is_ok',
        0,
        event.product.idMove ?? 0,
      );

      //ordenamos los productos por ubicacion
      await sortProductsByLocationId();
      add(FetchPickWithProductsEvent(pickWithProducts.pick?.id ?? 0));
      emit(ProductPendingSuccess());
    } catch (e, s) {
      emit(ProductPendingError());
      debugPrint('❌ Error _onPickingPendingEvent: $e, $s');
    }
  }

  //*metodo pra cambiar la novedad
  void _onSelectNovedadEvent(
    SelectNovedadEvent event,
    Emitter<PickingPickState> emit,
  ) {
    try {
      selectedNovedad = event.novedad;
      emit(SelectNovedadStateSuccess(event.novedad));
    } catch (e, s) {
      emit(SelectNovedadStateError('Errror al seleccionar novedad'));
      debugPrint('❌ Error en el SelectNovedadEvent $e ->$s');
    }
  }

  //*evento para establecer un proceso en ejecucion
  void _onSetIsProcessingEvent(
    SetIsProcessingEvent event,
    Emitter<PickingPickState> emit,
  ) {
    try {
      isProcessing = event.isProcessing;
      emit(SetIsProcessingState(isProcessing));
    } catch (e, s) {
      debugPrint("❌ Error en _onSetIsProcessingEvent: $e, $s");
    }
  }

  void _onAssignSubmuelleEvent(
    AssignSubmuelleEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      //realizamos la peticion para ocupar el muelle
      final responseMuele = await repositoryBatch.ocuparMuelle(
        idMuelle: event.muelle.id ?? 0,
        isFull: event.isOccupied,
      );

      if (responseMuele.result?.code != 200) {
        emit(SubMuelleOcupadoError(responseMuele.result?.msg ?? ''));
        return;
      }

      // Primero, actualizamos la base de datos para todos los productos
      for (var product in event.productsSeparate) {
        await db.pickProductsRepository.setFieldTablePickProducts(
          product.batchId ?? 0,
          product.idProduct ?? 0,
          'is_muelle',
          1,
          product.idMove ?? 0,
        );

        // Actualizamos el muelle del producto
        await db.pickProductsRepository.setFieldTablePickProducts(
          product.batchId ?? 0,
          product.idProduct ?? 0,
          'muelle_id',
          event.muelle.id ?? 0,
          product.idMove ?? 0,
        );

        // Actualizamos el nombre del muelle del producto
        await db.pickProductsRepository.setFieldStringTablePickProducts(
          product.batchId ?? 0,
          product.idProduct ?? 0,
          'location_dest_id',
          event.muelle.completeName ?? '',
          product.idMove ?? 0,
        );
        //Actualizamos el barcode del muelle del producto
        await db.pickProductsRepository.setFieldStringTablePickProducts(
          product.batchId ?? 0,
          product.idProduct ?? 0,
          'barcode_location_dest',
          event.muelle.barcode ?? '',
          product.idMove ?? 0,
        );
      }

      // Después, enviamos la petición a Odoo con todos los productos en una sola vez
      List<ListItem> itemsToSend = [];
      for (var product in event.productsSeparate) {
        // Traemos el tiempo de inicio de separación del producto desde la base de datos
        final userid = await PrefUtils.getUserId();

        DateTime fechaTransaccion = DateTime.now();
        String fechaFormateada = formatoFecha(fechaTransaccion);

        // Creamos los Item a enviar
        itemsToSend.add(
          ListItem(
            idMove: product.idMove ?? 0,
            idProducto: product.idProduct ?? 0,
            idLote: product.loteId ?? 0,
            idUbicacionDestino: event.muelle.id ?? 0,
            cantidadEnviada:
                (product.quantitySeparate ?? 0) > (product.quantity)
                ? product.quantity
                : product.quantitySeparate ?? 0,
            idOperario: userid,
            timeLine: product.timeSeparate == null
                ? 30.0
                : product.timeSeparate.toDouble(),
            fechaTransaccion:
                product.fechaTransaccion == "" ||
                    product.fechaTransaccion == null
                ? fechaFormateada
                : product.fechaTransaccion ?? "",
            observacion: product.observation == ""
                ? 'Sin novedad'
                : product.observation ?? "",
            dividida: false,
          ),
        );
      }
      final response = await repository.sendProductTransferPick(
        TransferRequest(
          idTransferencia: currentProduct.batchId ?? 0,
          listItems: itemsToSend,
        ),
        false,
      );
      if (response.result?.code == 200) {
        add(FetchPickWithProductsEvent(event.productsSeparate[0].batchId ?? 0));
        emit(
          SubMuelleEditSusses(
            '(${response.result?.result?.length ?? 0}) productos agregados al submuelle:\n' // Doble salto o dos puntos
            '${event.muelle.completeName}\n' // Nombre en su propia línea
            'correctamente',
          ),
        );
      } else {
        emit(SubMuelleEditFail('Error al asignar el submuelle'));
      }
    } catch (e, s) {
      emit(SubMuelleEditFail('Error al asignar el submuelle'));
      debugPrint("❌ Error en el AssignSubmuelleEvent :$s ->$s");
    }
  }

  //*evento para seleccionar un submuelle
  void _onSelectecSubMuelle(
    SelectedSubMuelleEvent event,
    Emitter<PickingPickState> emit,
  ) {
    try {
      subMuelleSelected = Muelles();
      subMuelleSelected = event.subMuelleSlected;
      emit(SelectSubMuelle(subMuelleSelected));
    } catch (e, s) {
      debugPrint("❌ Error bloc selectedSubMuelle $e -> $s");
    }
  }

  //*evento para ver la cantidad
  void _onShowQuantityEvent(
    ShowQuantityEvent event,
    Emitter<PickingPickState> emit,
  ) {
    try {
      viewQuantity = !viewQuantity;
      emit(ShowQuantityState(viewQuantity));
    } catch (e, s) {
      debugPrint("❌ Error en _onShowQuantityEvent: $e, $s");
    }
  }

  //*metodo para cambiar la cantidad seleccionada
  void _onChangeQuantitySelectedEvent(
    ChangeQuantitySeparate event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      // >= 0 (no > 0): con "cantidad 0 + novedad" el guard anterior nunca
      // escribía quantity_separate=0 en SQLite. sendProuctOdoo relee ese
      // campo fresco de la BD local antes de enviar (getProductPick), así
      // que quedaba con el valor previo (la cantidad solicitada por
      // defecto) y eso era lo que llegaba a Odoo, no el 0 reportado.
      if (event.quantity >= 0) {
        quantitySelected = event.quantity;
        await db.pickProductsRepository.setFieldTablePickProducts(
          pickWithProducts.pick?.id ?? 0,
          event.productId,
          'quantity_separate',
          event.quantity,
          event.idMove,
        );
      }
      emit(ChangeQuantitySeparateStateSuccess(quantitySelected));
    } catch (e, s) {
      emit(ChangeQuantitySeparateStateError('Error al separar cantidad'));
      debugPrint('❌ Error en ChangeQuantitySeparate: $e -> $s ');
    }
  }

  //*evento para aumentar la cantidad
  void _onAddQuantitySeparateEvent(
    AddQuantitySeparate event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      // `+ event.quantity`: antes solo se frenaba si ya estaba pasado, así
      // que con lo pedido completo (o fraccionado) aún sumaba una vez más.
      if (quantitySelected + event.quantity > (currentProduct.quantity ?? 0)) {
        return;
      } else {
        quantitySelected = quantitySelected + event.quantity;
        await db.pickProductsRepository.incremenQtyProductSeparate(
          pickWithProducts.pick?.id ?? 0,
          event.productId,
          event.idMove,
          event.quantity,
        );
        emit(ChangeQuantitySeparateStateSuccess(quantitySelected));
      }
    } catch (e, s) {
      emit(ChangeQuantitySeparateStateError('Error al aumentar cantidad'));
      debugPrint("❌ Error en el AddQuantitySeparate $e ->$s");
    }
  }

  void _onValidateFields(
    ValidateFieldsEvent event,
    Emitter<PickingPickState> emit,
  ) {
    try {
      switch (event.field) {
        case 'location':
          isLocationOk = event.isOk;
          break;
        case 'product':
          isProductOk = event.isOk;
          break;
        case 'locationDest':
          isLocationDestOk = event.isOk;
          break;
        case 'quantity':
          isQuantityOk = event.isOk;
          break;
      }
      emit(ValidateFieldsStateSuccess(event.isOk));
    } catch (e, s) {
      emit(ValidateFieldsStateError('Error al validar campos'));
      debugPrint("❌ Error en el ValidateFieldsEvent $e ->$s");
    }
  }

  //*metodo para cambiar el producto actual

  void _onChangeCurrentProduct(
    ChangeCurrentProduct event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      viewQuantity = false;
      emit(CurrentProductChangedStateLoading());

      // --- 1. Lógica de Marcado del Producto Actual (Pre-Envío) ---
      // Estas acciones se ejecutan sin importar si Odoo tiene éxito, ya que son locales.
      await db.pickProductsRepository.setFieldTablePickProducts(
        pickWithProducts.pick?.id ?? 0,
        event.currentProduct.idProduct ?? 0,
        'is_selected',
        0,
        currentProduct.idMove ?? 0,
      );

      // Cálculo de tiempo (Tu lógica original de cálculo de diferencia)
      DateTime dateTimeActuality = DateTime.parse(DateTime.now().toString());
      await db.pickProductsRepository.endStopwatchProduct(
        pickWithProducts.pick?.id ?? 0,
        dateTimeActuality.toString(),
        currentProduct.idProduct ?? 0,
        currentProduct.idMove ?? 0,
      );

      final starTimeProduct = await db.pickProductsRepository
          .getFieldTableProductsPick(
            currentProduct.batchId ?? 0,
            currentProduct.idProduct ?? 0,
            currentProduct.idMove ?? 0,
            "time_separate_start",
          );

      DateTime dateTimeStartProduct =
          starTimeProduct == "null" || starTimeProduct.isEmpty
          ? DateTime.parse(DateTime.now().toString())
          : DateTime.parse(starTimeProduct);

      Duration differenceProduct = dateTimeActuality.difference(
        dateTimeStartProduct,
      );
      double secondsDifferenceProduct =
          differenceProduct.inMilliseconds / 1000.0;

      await db.pickProductsRepository.totalStopwatchProduct(
        pickWithProducts.pick?.id ?? 0,
        currentProduct.idProduct ?? 0,
        currentProduct.idMove ?? 0,
        secondsDifferenceProduct,
      );

      // --- 2. PUNTO DE CONTROL CRÍTICO: Envío a Odoo ---
      // El 'await' aquí garantiza que el código ESPERA la respuesta antes de continuar.
      final response = await sendProuctOdoo();

      if (response.success == false) {
        // Si el envío falla (response.success es false, gracias a tu función SendResult),
        // EMITIMOS EL ERROR y SALIMOS DE LA FUNCIÓN. El currentProduct NO se actualiza.
        emit(
          SendProductPickOdooError(response.message),
        ); // Usamos el mensaje de error de la respuesta
        return;
      }

      // --- 3. Procesar el Siguiente Producto (Solo si el Envío a Odoo fue Éxito) ---

      // La lista filtrada se debe re-evaluar o re-obtener si es necesario.
      // Asumo que 'filteredProducts' está disponible y actualizado.
      final nextProducts = filteredProducts
          .where((product) => product.isSeparate == 0)
          .toList();

      if (nextProducts.isNotEmpty) {
        // Restablecemos los estados de la UI para el nuevo producto
        productIsOk = false;
        quantityIsOk = false;
        // locationDestIsOk también debe resetearse aquí: si queda en `true`
        // (heredado del producto anterior), LocationScannerWidget se
        // deshabilita (enabled requiere que los 4 flags estén en false) y el
        // escaneo de la ubicación de origen del nuevo producto no hace nada
        // hasta que LoadDataInfoEvent (asíncrono, vía FetchPickWithProducts)
        // lo corrija más tarde.
        locationDestIsOk = false;

        // Seleccionamos el siguiente producto de la lista
        currentProduct = nextProducts.first;

        // Lógica de ubicación
        if (currentProduct.locationId == oldLocation) {
          locationIsOk = true;
        } else {
          locationIsOk = false;
        }

        // Iniciamos el cronómetro del nuevo producto
        await db.pickProductsRepository.startStopwatch(
          pickWithProducts.pick?.id ?? 0,
          currentProduct.idProduct ?? 0,
          currentProduct.idMove ?? 0,
          DateTime.now().toString(),
        );
      } else {
        // No hay más productos pendientes. Podemos limpiar el currentProduct o dejar el estado de "terminado".
        debugPrint('✅ Todos los productos han sido separados.');
      }

      // --- 4. Emisión del Estado Final y Actualización de Lista ---

      emit(CurrentProductChangedState(currentProduct: currentProduct));

      // Forzar la actualización de la lista de productos
      add(FetchPickWithProductsEvent(pickWithProducts.pick?.id ?? 0));

      return;
    } catch (e, s) {
      // Manejo de cualquier excepción inesperada (conexión, base de datos)
      emit(
        CurrentProductChangedStateError(
          'Error crítico al procesar el cambio de producto.',
        ),
      );
      debugPrint("❌ Error en el ChangeCurrentProduct $e ->$s");
    }
  }

  //*metodo para enviar al wms
  /// Cantidad que se puede enviar a Odoo. Pick por pedido ("pick") y
  /// componentes comparten este bloc: el exceso solo vale para componentes
  /// (producción, con su permiso); en pick por pedido se limita a lo pedido.
  /// Todo envío de cantidades debe pasar por aquí.
  Future<dynamic> _cantidadPermitida(
    int pickId,
    dynamic cantidad,
    dynamic pedido,
  ) async {
    final enviar = (cantidad ?? 0) as num;
    final maximo = (pedido ?? 0) as num;
    if (enviar <= maximo) return enviar;
    final pick = await db.pickRepository.getPickById(pickId);
    // Pick no encontrado: se limita, el exceso es la excepción.
    if (pick != null && pick.typePick != 'pick') return enviar;
    debugPrint(
        '⛔ Pick $pickId: se intentó enviar $enviar (pedido $maximo); se limita');
    return maximo;
  }

  Future<SendResult> sendProuctOdoo() async {
    try {
      DateTime dateTimeActuality = DateTime.parse(DateTime.now().toString());
      //traemos un producto de la base de datos  ya anteriormente guardado
      final product = await db.pickProductsRepository.getProductPick(
        pickWithProducts.pick?.id ?? 0,
        currentProduct.idProduct ?? 0,
        currentProduct.idMove ?? 0,
      );

      double secondsDifference = 0.0;
      // Verificación si la fecha de inicio es nula o vacía
      // Si `startTime` tiene un valor, continúa con el cálculo
      try {
        // Calcular la diferencia entre la fecha actual y la fecha de inicio
        Duration difference = dateTimeActuality.difference(DateTime.now());
        // Obtener la diferencia en segundos
        secondsDifference = difference.inMilliseconds / 1000.0;
        debugPrint("Diferencia en segundos: $secondsDifference");
      } catch (e) {
        // Si ocurre algún error durante el parseo (por ejemplo, formato incorrecto)
        debugPrint("❌ Error al parsear la fecha: $e");
      }

      final userid = await PrefUtils.getUserId();

      //enviamos el producto a odoo

      DateTime fechaTransaccion = DateTime.now();
      String fechaFormateada = formatoFecha(fechaTransaccion);

      final response = await repository.sendProductTransferPick(
        TransferRequest(
          idTransferencia: currentProduct.batchId ?? 0,
          listItems: [
            ListItem(
              idMove: product?.idMove ?? 0,
              idProducto: product?.idProduct ?? 0,
              idLote: product?.loteId ?? 0,
              idUbicacionDestino: product?.muelleId ?? 0,

              cantidadEnviada: await _cantidadPermitida(
                pickWithProducts.pick?.id ?? 0,
                product?.quantitySeparate,
                product?.quantity,
              ),
              idOperario: userid,
              timeLine: product?.timeSeparate == null
                  ? 30.0
                  : product?.timeSeparate.toDouble(),
              fechaTransaccion:
                  product?.fechaTransaccion == "" ||
                      product?.fechaTransaccion == null
                  ? fechaFormateada
                  : product?.fechaTransaccion ?? "",
              observacion: product?.observation == ""
                  ? 'Sin novedad'
                  : product?.observation ?? "",
              dividida: false,
            ),
          ],
        ),
        false,
      );

      if (response.result?.code == 200) {
        //recorremos todos los resultados de la respuesta
        for (var resultProduct in response.result!.result!) {
          await db.pickProductsRepository.setFieldTablePickProducts(
            resultProduct.idTransferencia ?? 0,
            resultProduct.idProduct ?? 0,
            'is_send_odoo',
            1,
            resultProduct.idMove ?? 0,
          );
        }
        return SendResult(
          success: true,
          message: 'Producto enviado exitosamente',
        );
      } else {
        quantityIsOk = true;
        //elementos que no se pudieron enviar a odoo
        await db.pickProductsRepository.setFieldTablePickProducts(
          product?.batchId ?? 0,
          product?.idProduct ?? 0,
          'is_send_odoo',
          0,
          product?.idMove ?? 0,
        );
        return SendResult(
          success: false,
          message: response.result?.msg ?? 'Error al enviar el producto',
        );
      }
    } catch (e, s) {
      debugPrint("❌ Error en el sendProuctOdoo $e ->$s ");
      return SendResult(success: false, message: 'Error inesperado: $e');
    }
  }

  //*metodo para validar la cantidad del producto
  void _onChangeQuantityIsOkEvent(
    ChangeIsOkQuantity event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      if (event.isOk) {
        await db.pickProductsRepository.setFieldTablePickProducts(
          event.batchId,
          event.productId,
          'is_quantity_is_ok',
          1,
          event.idMove,
        );
      }
      quantityIsOk = event.isOk;
      emit(ChangeQuantityIsOkState(quantityIsOk));
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeIsOkQuantity $e ->$s");
    }
  }

  //*metodo para validar la ubicacion de origen

  void _onChangeLocationIsOkEvent(
    ChangeLocationIsOkEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      if (isLocationOk) {
        await db.pickProductsRepository.setFieldTablePickProducts(
          event.batchId,
          event.productId,
          'is_location_is_ok',
          1,
          event.idMove,
        );
        // cuando se lea la ubicacion se selecciona el batch
        await db.pickRepository.setFieldTablePick(
          event.batchId,
          'is_selected',
          1,
        );
        locationIsOk = true;
        emit(ChangeLocationIsOkState(locationIsOk));
      }
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeLocationIsOkEvent $e ->$s");
    }
  }

  //*metodo para validar la ubicacion de destino
  void _onChangeLocationDestIsOkEvent(
    ChangeLocationDestIsOkEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      if (event.locationDestIsOk) {
        await db.pickProductsRepository.setFieldTablePickProducts(
          event.batchId,
          event.productId,
          'location_dest_is_ok',
          1,
          event.idMove,
        );
      }
      locationDestIsOk = event.locationDestIsOk;
      emit(ChangeLocationDestIsOkState(locationDestIsOk));
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeLocationDestIsOkEvent $e ->$s");
    }
  }

  //*metodo para validar el producto

  void _onChangeProductIsOkEvent(
    ChangeProductIsOkEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      if (event.productIsOk) {
        //empezamos el tiempo de separacion del batch y del producto
        await db.pickProductsRepository.startStopwatch(
          event.batchId,
          event.productId,
          event.idMove,
          DateTime.now().toString(),
        );

        //calculamos la fecha de transaccion
        DateTime fechaTransaccion = DateTime.now();
        String fechaFormateada = formatoFecha(fechaTransaccion);
        //agregamos la fecha de transaccion
        await db.pickProductsRepository.dateTransaccionProduct(
          event.batchId,
          fechaFormateada,
          event.productId,
          event.idMove,
        );

        await db.pickProductsRepository.setFieldTablePickProducts(
          event.batchId,
          event.productId,
          'is_quantity_is_ok',
          1,
          event.idMove,
        );
        quantityIsOk = event.productIsOk;

        await db.pickProductsRepository.setFieldTablePickProducts(
          event.batchId,
          event.productId,
          'is_selected',
          1,
          event.idMove,
        );
        await db.pickProductsRepository.setFieldTablePickProducts(
          event.batchId,
          event.productId,
          'product_is_ok',
          1,
          event.idMove,
        );
      }
      productIsOk = event.productIsOk;
      emit(ChangeProductIsOkState(productIsOk));
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeProductIsOkEvent $e ->$s");
    }
  }

  //* metodo para cargar la configuracion del usuario
  void _onLoadConfigurationsUserEvent(
    LoadConfigurationsUser event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      emit(ConfigurationLoading());
      int userId = await PrefUtils.getUserId();
      final response =
          await getIt<ConfiguracionCacheService>().getConfiguration(userId);

      if (response != null) {
        emit(ConfigurationPickingLoaded(response));
        configurations = response;
      } else {
        emit(ConfigurationError('Error al cargar LoadConfigurationsUser'));
      }
    } catch (e, s) {
      debugPrint('❌ Error en LoadConfigurationsUser $e =>$s');
    }
  }

  //* metodo para cargar las variables de la vista dependiendo del estado de los productos y del batch
  void _onLoadDataInfoEvent(
    LoadDataInfoEvent event,
    Emitter<PickingPickState> emit,
  ) {
    try {
      emit(LoadDataInfoLoading());

      // 🔍 Filtrar productos con isSeparate == 0
      final separatedProducts = filteredProducts
          .where((p) => p.isSeparate == 0)
          .toList();

      if (separatedProducts.length != 0) {
        currentProduct = separatedProducts.first;
        if (currentProduct.locationId == oldLocation) {
          locationIsOk = true;
        } else {
          locationIsOk = currentProduct.isLocationIsOk == 1 ? true : false;
        }
        productIsOk = currentProduct.productIsOk == false
            ? false
            : currentProduct.productIsOk == 1
            ? true
            : false;
        locationDestIsOk = currentProduct.locationDestIsOk == 1 ? true : false;
        quantityIsOk = currentProduct.isQuantityIsOk == 1 ? true : false;
        index = pickWithProducts.pick?.indexList ?? 0;
        quantitySelected = currentProduct.quantitySeparate ?? 0;
        _isProcessing = false;
      }

      emit(LoadDataInfoSuccess());
    } catch (e, s) {
      emit(LoadDataInfoError("Error al cargar las variables de estado"));
      debugPrint("❌ Error en  LoadDataInfoEvent $e ->$s");
    }
  }

  //*evento para obtener los barcodes de un producto por paquete
  void _onFetchBarcodesProductEvent(
    FetchBarcodesProductEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      listOfBarcodes.clear();

      listOfBarcodes = await db.barcodesPackagesRepository.getBarcodesProduct(
        pickWithProducts.pick?.id ?? 0,
        currentProduct.idProduct ?? 0,
        currentProduct.idMove ?? 0,
        "pick",
      );
      //mostrmaos los datos del producto
      debugPrint("Producto ID: ${currentProduct.toMap()}");
      debugPrint("listOfBarcodes: ${listOfBarcodes.length}");
      emit(BarcodesProductLoadedState(listOfBarcodes: listOfBarcodes));
    } catch (e, s) {
      debugPrint("❌ Error en _onFetchBarcodesProductEvent: $e, $s");
    }
  }

  void _onFetchPickWithProductsEvent(
    FetchPickWithProductsEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      debugPrint('Fetching pick with ID: ${event.pickId}');

      // ⛔️ Evitamos wipes por peticiones con id 0 (carreras entre eventos en
      // la última línea). Si llega un id inválido NO borramos el batch actual.
      if (event.pickId == 0) {
        debugPrint('⚠️ FetchPickWithProductsEvent ignorado: pickId == 0');
        return;
      }

      final response = await db.pickProductsRepository.getPickWithProducts(
        event.pickId,
      );

      // Solo reemplazamos el batch en memoria si la carga trae info completa.
      if (response != null &&
          response.pick != null &&
          (response.products?.isNotEmpty ?? false)) {
        pickWithProducts = response;

        listProducts.clear();
        listProducts.addAll(pickWithProducts.products!);

        filteredProducts.clear();
        filteredProducts.addAll(pickWithProducts.products!);

        await sortProductsByLocationId();

        add(LoadDataInfoEvent());
        getPosicions();
        products();

        add(FetchBarcodesProductEvent());

        emit(
          LoadProductsBatchSuccesStateBD(listOfProductsBatch: filteredProducts),
        );
      } else {
        // No sobreescribimos pickWithProducts: así no perdemos el batch actual
        // por un fetch vacío/espurio.
        debugPrint('No se encontró info completa del batch: ${event.pickId}');
        emit(EmptyProductsPick());
      }
    } catch (e, s) {
      debugPrint("❌ Error en el FetchBatchWithProductsEvent $e ->$s");
    }
  }

  void products() {
    try {
      // Usamos un Set para evitar duplicados y mejorar el rendimiento de búsqueda
      Set<String> productIdsSet = {};
      // Recorremos los productos del batch
      for (var product in filteredProducts) {
        // Validamos que el productId no sea nulo y lo convertimos a String
        if (product.productId != null) {
          productIdsSet.add(product.productId.toString());
        }
      }
      // Asignamos el Set a la lista, si es necesario
      listOfProductsName = productIdsSet.toList();
    } catch (e, s) {
      debugPrint("❌ Error en el products $e ->$s");
    }
  }

  void getPosicions() {
    try {
      // Usar un Set para evitar duplicados automáticamente
      Set<String> positionsSet = {};
      // Usamos un filtro para no tener que comprobar locationId en cada iteración
      for (var product in filteredProducts) {
        // Solo añadimos locationId si no es nulo ni vacío
        String locationId = product.locationId ?? '';
        if (locationId.isNotEmpty) {
          positionsSet.add(locationId);
        }
      }

      // Convertimos el Set a lista si es necesario
      positionsOrigen = positionsSet.toList();
    } catch (e, s) {
      debugPrint("❌ Error en getPosicions: $e -> $s");
    }
  }

  //*metodo para ordenar los productos por ubicacion
  Future<List<ProductsBatch>> sortProductsByLocationId() async {
    try {
      final products = filteredProducts;
      final batch = pickWithProducts.pick;

      //traemos el batch actualizado
      final batchUpdated = await db.pickRepository.getPickById(batch?.id ?? 0);

      //ORDENAMOS LOS PRODUCTOS SEGUN EL ORDENAMIENTO QUE DIGA EL BATCH
      switch (batchUpdated?.orderBy) {
        case "removal_priority":
          {
            if (batchUpdated?.orderPicking == "asc") {
              products.sort((a, b) {
                return a.rimovalPriority!.compareTo(b.rimovalPriority!);
              });
            } else {
              products.sort((a, b) {
                return b.rimovalPriority!.compareTo(a.rimovalPriority!);
              });
            }
          }
          break;
        case "location_name":
          {
            if (batchUpdated?.orderPicking == "asc") {
              products.sort((a, b) {
                return a.locationId!.compareTo(b.locationId!);
              });
            } else {
              products.sort((a, b) {
                return b.locationId!.compareTo(a.locationId!);
              });
            }
          }
          break;
        case "product_name":
          {
            if (batchUpdated?.orderPicking == "asc") {
              products.sort((a, b) {
                return a.productId!.compareTo(b.productId!);
              });
            } else {
              products.sort((a, b) {
                return b.productId!.compareTo(a.productId!);
              });
            }
          }
          break;
      }

      // Filtrar los productos con isPending == 1
      List<ProductsBatch> pendingProducts = products
          .where((product) => product.isPending == 1)
          .toList();

      // Filtrar los productos que no están pendientes
      List<ProductsBatch> nonPendingProducts = products
          .where((product) => product.isPending != 1)
          .toList();

      // Concatenar los productos no pendientes con los productos pendientes al final
      filteredProducts.clear();
      filteredProducts.addAll(nonPendingProducts);
      filteredProducts.addAll(pendingProducts);

      return filteredProducts;
    } catch (e, s) {
      debugPrint("❌ Error en el sortProductsByLocationId $e ->$s");
      return [];
    }
  }

  //*evento para obtener todas las novedades
  void _onLoadAllNovedadesEvent(
    LoadAllNovedadesPickEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    try {
      final response = await getIt<NovedadesCacheService>().getAll();
      novedades = response;
      debugPrint("novedades: ${novedades.length}");
      emit(NovedadesLoadedState(listOfNovedades: novedades));
    } catch (e, s) {
      debugPrint("❌ Error en __onLoadAllNovedadesEvent: $e, $s");
    }
  }

  void _onFetchPickingPickFromDBEvent(
    FetchPickingPickFromDBEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    emit(PickingPickBDLoading());
    try {
      // Aquí llamas a tu repositorio para obtener los datos
      final result = await db.pickRepository.getAllPickingPicks('pick');
      listOfPick.clear();
      listOfPickFiltered.clear();

      if (result.isNotEmpty) {
        listOfPick = result;
        listOfPickFiltered = List.from(result);
        _applySorting();

        emit(PickingPickLoadedBD(listOfPickFiltered));
        return;
      }
      emit(PickingPickLoadedBD([]));
    } catch (e) {
      emit(PickingPickError(e.toString()));
    }
  }

  void _onFetchPickingPickEvent(
    FetchPickingPickEvent event,
    Emitter<PickingPickState> emit,
  ) async {
    emit(PickingPickLoading());
    try {
      // --- PROTECCIÓN DE PENDIENTES OFFLINE ---
      // Antes de borrar la data local (delePick), aseguramos que no se pierdan
      // productos escaneados sin conexión (is_send_odoo = 0).
      final locales = await db.pickProductsRepository.getProducts();
      final pendientes = locales.where((p) => p.isSendOdoo == 0).toList();
      if (pendientes.isNotEmpty) {
        if (await _networkInfo.isConnected) {
          // hay conexión → los enviamos primero, luego sí refrescamos
          for (final product in pendientes) {
            await _sendPendingProductToOdoo(product);
          }
        } else {
          // sin conexión → NO borramos nada; avisamos y restauramos la lista
          // local (no destructivo), dejando los pendientes intactos.
          emit(PickingOkBlockedPendingSendPick(pendientes.length));
          add(FetchPickingPickFromDBEvent(false));
          return;
        }
      }

      await DataBaseSqlite().delePick('pick');
      oldLocation = '';

      // Aquí llamas a tu repositorio para obtener los datos
      final result = await pickingPickRepository.resPicks(event.isLoadinDialog);

      // Guardar secuencia y placa de los encabezados

      //validacion de la version de la app
      if ((result.updateVersion ?? false) == true) {
        emit(NeedUpdateVersionState());
      }

      if (result.result?.isNotEmpty == true) {
        await db.pickRepository.insertAllPickingPicks(result.result!, 'pick');
        // Convertir el mapa en una lista de productos únicos con cantidades sumadas
        final productsIterable = _extractAllProducts(
          result.result!,
        ).toList(growable: false);

        final sentProductsIterable = _getAllSentProducts(
          result.result!,
        ).toList(growable: false);

        final allBarcodes = _extractAllBarcodes(
          result.result!,
        ).toList(growable: false);

        debugPrint('productsToInsert: ${productsIterable.length}');
        debugPrint('sentProductsIterable: ${sentProductsIterable.length}');
        debugPrint('allBarcodes: ${allBarcodes.length}');

        // Enviar la lista agrupada a insertBatchProducts
        await db.pickProductsRepository.insertPickProducts(
          productsIterable,
          'pick',
        );

        await db.pickProductsRepository.insertPickProducts(
          sentProductsIterable,
          'pick',
        );

        if (allBarcodes.isNotEmpty) {
          // Enviar la lista agrupada a insertBarcodesPackageProduct
          await DataBaseSqlite().barcodesPackagesRepository
              .insertOrUpdateBarcodes(allBarcodes, 'pick');
        }

        add(FetchPickingPickFromDBEvent(true));
        emit(PickingPickLoaded(
          result.result ?? [],
          secuencia: secuencia,
          placa: placa,
        ));
        return;
      } else {
        listOfPick = [];
        listOfPickFiltered = [];
        emit(PickingPickLoaded(
          result.result ?? [],
          secuencia: secuencia,
          placa: placa,
        ));
      }
    } catch (e) {
      emit(PickingPickError(e.toString()));
    }
  }

  void getMuelles() {
    try {
      muelles.clear();
      if (pickWithProducts.pick?.muelle?.isNotEmpty == true) {
        muelles.add(pickWithProducts.pick?.muelle ?? '');
      }
    } catch (e, s) {
      debugPrint("❌ Error en el getMuelles $e ->$s");
    }
  }

  Iterable<ProductsBatch> _extractAllProducts(List<ResultPick> batches) sync* {
    for (final batch in batches) {
      if (batch.lineasTransferencia != null) {
        yield* batch.lineasTransferencia!;
      }
    }
  }

  Iterable<ProductsBatch> _getAllSentProducts(List<ResultPick> batches) sync* {
    for (final batch in batches) {
      if (batch.lineasTransferenciaEnviadas != null) {
        yield* batch.lineasTransferenciaEnviadas!;
      }
    }
  }

  Iterable<Barcodes> _extractAllBarcodes(List<ResultPick> batches) sync* {
    for (final batch in batches) {
      if (batch.lineasTransferencia == null) continue;

      for (final product in batch.lineasTransferencia!) {
        if (product.productPacking != null) {
          yield* product.productPacking!;
        }
        if (product.otherBarcode != null) {
          yield* product.otherBarcode!;
        }
      }
    }
  }

  String formatSecondsToHHMMSS(double secondsDecimal) {
    try {
      // Redondear a los segundos más cercanos
      int totalSeconds = secondsDecimal.round();

      // Calcular horas, minutos y segundos
      int hours = totalSeconds ~/ 3600;
      int minutes = (totalSeconds % 3600) ~/ 60;
      int seconds = totalSeconds % 60;

      // Formatear en 00:00:00
      String formattedTime =
          '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';

      return formattedTime;
    } catch (e, s) {
      debugPrint("❌ Error en el formatSecondsToHHMMSS $e ->$s");
      return "";
    }
  }

  /// Relee los productos del pick desde SQLite y actualiza
  /// `pickWithProducts.products` (base de [calcularUnidadesSeparadas]).
  /// Devuelve la lista fresca, o la de memoria si la lectura falla. Úsalo
  /// antes de decidir el cierre del pick, para no depender de que un
  /// `FetchPickWithProductsEvent` ya haya terminado.
  Future<List<ProductsBatch>> reloadPickProductsFromDb() async {
    try {
      final response = await db.pickProductsRepository.getPickWithProducts(
        pickWithProducts.pick?.id ?? 0,
      );
      final fresh = response?.products;
      if (fresh != null && fresh.isNotEmpty) {
        pickWithProducts.products = fresh;
        return fresh;
      }
    } catch (e, s) {
      debugPrint("❌ Error en reloadPickProductsFromDb: $e -> $s");
    }
    return pickWithProducts.products ?? [];
  }

  String calcularUnidadesSeparadas() {
    try {
      if (pickWithProducts.products == null ||
          pickWithProducts.products!.isEmpty) {
        return "0.0";
      }
      dynamic totalSeparadas = 0;
      dynamic totalCantidades = 0;
      for (var product in pickWithProducts.products!) {
        totalSeparadas += product.quantitySeparate ?? 0;
        totalCantidades += (product.quantity) ?? 0; // Aseguramos que sea int
      }
      // Evitar división por cero
      if (totalCantidades == 0) {
        return "0.0";
      }
      final progress = (totalSeparadas / totalCantidades) * 100;
      return progress.toStringAsFixed(2);
    } catch (e, s) {
      debugPrint("❌ Error en el calcularUnidadesSeparadas $e ->$s");
      return '';
    }
  }
}

class SendResult {
  final bool success;
  final String message;
  SendResult({required this.success, required this.message});

  factory SendResult.fromJson(Map<String, dynamic> json) {
    return SendResult(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {'success': success, 'message': message};
  }
}
