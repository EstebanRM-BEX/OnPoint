// ignore_for_file: unnecessary_null_comparison, collection_methods_unrelated_type, unnecessary_type_check

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/features/user/data/models/user_configuration_model.dart';
import 'package:wms_app/core/utils/formats_utils.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/user/domain/entities/user_novelty.dart';
import 'package:wms_app/core/services/configuracion_cache_service.dart';
import 'package:wms_app/core/services/novedades_cache_service.dart';
import 'package:wms_app/src/presentation/models/response_ubicaciones_model.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_ubicaciones/paginador_ubicaciones.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_ubicaciones/ubicaciones_repository.dart';
import 'package:wms_app/features/inventario/domain/usecases/get_url_imagen_producto.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/src/presentation/views/transferencias/data/transferencias_repository.dart';
import 'package:wms_app/src/presentation/views/transferencias/models/requets_transfer_model.dart';
import 'package:wms_app/src/presentation/views/transferencias/models/response_transferencias.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';
import 'package:wms_app/core/bloc/safe_bloc_mixin.dart';

part 'transferencia_event.dart';
part 'transferencia_state.dart';

class TransferenciaBloc extends Bloc<TransferenciaEvent, TransferenciaState> with SafeBlocMixin<TransferenciaEvent, TransferenciaState> {
  //*controller de busqueda
  TextEditingController searchControllerTransfer = TextEditingController();
  TextEditingController segundaUnidadController = TextEditingController();
  //*variables para validar
  bool isKeyboardVisible = false;
  bool isHome = true;

  //*repositorio
  final TransferenciasRepository _transferenciasRepository =
      TransferenciasRepository();

  TextEditingController searchControllerLocationDest = TextEditingController();

  //*base de datos
  DataBaseSqlite db = DataBaseSqlite();

  //*configuracion del usuario //permisos
  UserConfigurationModel configurations = UserConfigurationModel();

  //*lista de todas las pocisiones de los productos del batchs
  List<String> positionsOrigen = [];
  String selectedAlmacen = '';
  //lista de transferencias
  List<ResultTransFerencias> transferencias = [];
  List<ResultTransFerencias> entregas = [];

  List<ResultTransFerencias> transferenciasDB = [];
  List<ResultTransFerencias> transferenciasDbFilters = [];

  List<ResultTransFerencias> entregaProductosDB = [];
  List<ResultTransFerencias> entregaProductosBDFilters = [];

  List<LineasTransferenciaTrans> listProductsTransfer = [];
  //*lista de productos de un una entrada
  List<String> listOfProductsName = [];

  // id_move que debe mostrarse primero en "por hacer" en el próximo
  // GetPorductsToTransfer (fusión al deshacer, o remanente de un split).
  // Se consume y limpia en _onGetProductsToTransfer.
  int? priorityIdMoveTransfer;

  LineasTransferenciaTrans currentProduct = LineasTransferenciaTrans();
  ResultUbicaciones currentLocationDest = ResultUbicaciones();

  // //*validaciones de campos del estado de la vista
  bool isLocationOk = true;
  bool isProductOk = true;
  bool isLocationDestOk = true;
  bool isQuantityOk = true;

  String oldLocation = '';

  String selectedNovedad = '';
  String selectedLocation = '';
  //*valores de scanvalue

  dynamic quantitySelected = 0;
  String scannedValue1 = '';
  String scannedValue2 = '';
  String scannedValue3 = '';
  String scannedValue4 = '';
  String scannedValue5 = '';

  //*variables para validar
  bool locationIsOk = false;
  bool productIsOk = false;
  bool locationDestIsOk = false;
  bool quantityIsOk = false;
  bool quantityEdit = false;

  bool viewQuantity = false;

  //*lista de novedades
  List<Novedad> novedades = [];
  //*lista de barcodes
  List<Barcodes> listOfBarcodes = [];
  List<Barcodes> listAllOfBarcodes = [];

  //*lista de ubicaciones
  //*ubicaciones: páginas de una consulta a SQLite (hasta ~19 mil por
  //cliente; ya no se cargan completas en memoria). Ver
  //docs/plan_ubicaciones_sqlite.md.
  late final PaginadorUbicaciones paginadorUbicaciones =
      PaginadorUbicaciones(() => db.ubicacionesRepository);
  List<ResultUbicaciones> get ubicacionesFilters => paginadorUbicaciones.items;
  bool get hayMasUbicaciones => paginadorUbicaciones.hayMas;
  int get versionUbicaciones => paginadorUbicaciones.version;

  List<String> tiposTransferencia = [];
  bool isExpanded = false;

  //*metodo para empezar o terminar timepo

  //tranferencia actual
  ResultTransFerencias currentTransferencia = ResultTransFerencias();

  //repositorio de inventario

  TransferenciaBloc() : super(TransferenciaInitial()) {
    on<TransferenciaEvent>((event, emit) {});
    //metodo para obtener todas las transferencias
    on<FetchAllTransferencias>(_onfetchTransferencias);
    //metodo para obtener todas las transferencias de la base de datos
    on<FetchAllTransferenciasDB>(_onfetchTransferenciasDB);
    //metodo para cargar la transferencia actual
    on<CurrentTransferencia>(_oncurrentTransferencia);

    // buscar una orden de compra
    on<SearchTransferEvent>(_onSearchOrderEvent);

    //*obtener las configuraciones y permisos del usuario desde la bd
    on<LoadConfigurationsUserTransfer>(_onLoadConfigurationsUserEvent);

    //*obtener todos los productos de una transferencia
    on<GetPorductsToTransfer>(_onGetProductsToTransfer);

    //*evento para cargar la info del producto
    on<FetchPorductTransfer>(_onFetchPorductTransfer);

    //todo: estados para la sepracion

    on<ValidateFieldsEvent>(_onValidateFields);

    //*cambiar el estado de las variables
    on<ChangeLocationIsOkEvent>(_onChangeLocationIsOkEvent);
    on<ChangeLocationDestIsOkEvent>(_onChangeLocationDestIsOkEvent);
    on<ChangeProductIsOkEvent>(_onChangeProductIsOkEvent);
    on<ChangeIsOkQuantity>(_onChangeQuantityIsOkEvent);

    //*evento para cambiar la cantidad seleccionada
    on<ChangeQuantitySeparate>(_onChangeQuantitySelectedEvent);
    on<AddQuantitySeparate>(_onAddQuantitySeparateEvent);

    //*evento para ver la cantidad
    on<ShowQuantityEvent>(_onShowQuantityEvent);
    //* evento para empezar o terminar el tiempo
    on<StartOrStopTimeTransfer>(_onStartOrStopTimeTransfer);

    //*asignar un usuario a una orden de compra
    on<AssignUserToTransfer>(_onAssignUserToTransfer);
    //*finalizarRececpcionProducto
    on<FinalizarTransferProducto>(_onFinalizaTransferProducto);

    //*finalizarRececpcionProductoSplit
    on<FinalizarTransferProductoSplit>(_onFinalizarTransferProductoSplit);

    //*metodo para enviar el producto a wms
    on<SendProductToTransfer>(_onSendProductToTransfer);

    //*metodo para cargar las ubicaciones
    on<LoadLocations>(_onLoadLocations);

    //*metodo para crear barckorder o no
    on<CreateBackOrderOrNot>(_onCreateBackOrder);

    //*evento para obtener las novedades
    on<LoadAllNovedadesTransferEvent>(_onLoadAllNovedadesEvent);

    //*metodo para filtrar todas las transferencias segun su warehouseName
    on<FilterTransferByWarehouse>(_onFilterTransferByWarehouse);

    //*Metodo para comprobar disponibilidad
    on<CheckAvailabilityEvent>(_onCheckAvailabilityEvent);

    //metodo para limpiar datos
    on<CleanFieldsEvent>(_onClearFieldsEvent);

    //metodo para buscar una ubicacion
    // restartable: cada tecla cancela la búsqueda anterior (debounce en el
    // handler).
    on<SearchLocationEvent>(
      _onSearchLocationEvent,
      transformer: restartable(),
    );
    on<LoadMoreUbicacionesTransferEvent>(_onLoadMoreUbicaciones, transformer: droppable());

    ///filtrar transferenica por el type
    on<FilterTransferByTypeEvent>(_onFilterTransferByTypeEvent);

    on<FilterUbicacionesAlmacenEvent>(
      _onFilterUbicacionesEvent,
      transformer: restartable(),
    );

    //*metodo para validar la confirmacion
    on<ValidateConfirmEvent>(_onValidateConfirmEvent);

    //metodo para eliminar una linea enviada
    on<DeleteLineTransferEvent>(_onDeleteLineTransferEvent);

    // ToggleProductExpansionEvent
    on<ToggleProductExpansionEvent>(_onToggleProductExpansionEvent);

    //TODO PARA ENTRADA DE PRODUCTOS
    //metodo para obtener todas las transferencias
    on<FetchAllEntrega>(_onfetchEntrega);
    //metodo para obtener todas las transferencias de la base de datos
    on<FetchAllEntregaDB>(_onfetchEntradaDB);
    on<ViewProductImageEvent>(_onViewProductImageEvent);
  }

  void _onViewProductImageEvent(
      ViewProductImageEvent event, Emitter<TransferenciaState> emit) async {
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

  void _onToggleProductExpansionEvent(
      ToggleProductExpansionEvent event, Emitter<TransferenciaState> emit) {
    debugPrint('isExpanded: $isExpanded');
    isExpanded = event.isExpanded;
    emit(ProductExpansionToggled(isExpanded));
  }

//metodo para eliminar una linea enviada
  void _onDeleteLineTransferEvent(
      DeleteLineTransferEvent event, Emitter<TransferenciaState> emit) async {
    try {
      emit(DeleteLineTransferLoading());
      final response = await _transferenciasRepository.deleteLineTransfer(
          event.idMove, false);

      if (response.result?.code == 200) {
        // El backend ya devuelve la línea "por hacer" completa y final (si
        // el producto coincidía en id_move+lote+ubicación origen/destino con
        // una demanda pendiente existente, ya viene fusionada/sumada desde
        // Odoo). No se resetea la fila en el sitio: se reemplaza por la
        // que indica el backend (ver mergeLineAfterDelete).
        final resultado = response.result?.result;
        if (resultado != null) {
          await db.productTransferenciaRepository.mergeLineAfterDelete(
            event.idTransfer,
            event.idMove,
            event.idProduct,
            resultado,
          );
          priorityIdMoveTransfer = resultado.idMove;
        }
        add(GetPorductsToTransfer(event.idTransfer));
        emit(DeleteLineTransferSuccess());
      } else {
        emit(DeleteLineTransferFailure(
            response.result?.msg ?? 'Error desconocido'));
      }
    } catch (e, s) {
      emit(DeleteLineTransferFailure('Error al eliminar la linea'));
      debugPrint('Error en el _onDeleteLineTransferEvent: $e, $s');
    }
  }

  void _onValidateConfirmEvent(
      ValidateConfirmEvent event, Emitter<TransferenciaState> emit) async {
    try {
      emit(ValidateConfirmLoading());
      final response = await _transferenciasRepository.confirmationValidate(
          event.idRecepcion, event.isBackOrder, false);

      if (response.result?.code == 200) {
        add(StartOrStopTimeTransfer(
          event.idRecepcion,
          'end_time_transfer',
        ));
        emit(ValidateConfirmSuccess(
            event.isBackOrder, response.result?.msg ?? ""));
      } else {
        emit(ValidateConfirmFailure(response.result?.msg ?? ''));
      }
    } catch (e, s) {
      emit(ValidateConfirmFailure('Error al validar la confirmacion'));
      debugPrint('Error en el _onValidateConfirmEvent: $e, $s');
    }
  }

  void _onCreateBackOrder(
      CreateBackOrderOrNot event, Emitter<TransferenciaState> emit) async {
    try {
      emit(CreateBackOrderOrNotLoading());
      final response = await _transferenciasRepository.validateTransfer(
          event.idRecepcion, event.isBackOrder, false);

      if (response.result?.code == 200) {
        add(StartOrStopTimeTransfer(
          event.idRecepcion,
          'end_time_transfer',
        ));

        debugPrint(
          'response.result?.code: ${response.result?.code}  response.result?.msg: ${response.result?.msg}',
        );

        emit(CreateBackOrderOrNotSuccess(
            event.isBackOrder, response.result?.msg ?? ""));
      } else {
        emit(CreateBackOrderOrNotFailure(
            response.result?.msg ?? '', event.isBackOrder));
      }
    } catch (e, s) {
      emit(CreateBackOrderOrNotFailure(
          'Error al crear la backorder', event.isBackOrder));
      debugPrint('Error en el _onCreateBackOrder: $e, $s');
    }
  }

  //metodo para obtener todas las transferencias de la base de datos

  void _onfetchEntradaDB(
      FetchAllEntregaDB event, Emitter<TransferenciaState> emit) async {
    try {
      emit(EntregaLoadingBD());

      entregaProductosDB.clear();
      entregaProductosBDFilters.clear();
      final response =
          await db.transferenciaRepository.getAllTransferencias('entrega');

      if (response.isNotEmpty) {
        entregaProductosDB = response;
        entregaProductosBDFilters = response;
        emit(EntregaBDLoaded(entregaProductosBDFilters, event.isLoadingDialog));
        //cargamos novedades y ubicaciones
      } else {
        emit(EntregaErrorBD('No se encontraron transferencias'));
      }
    } catch (e, s) {
      debugPrint('Error en el fetch de transferencias: $e=>$s');
    }
  }

  //metodo para traer todas las transferencias
  _onfetchEntrega(
      FetchAllEntrega event, Emitter<TransferenciaState> emit) async {
    try {
      emit(EntregaLoading());
      entregaProductosBDFilters.clear();
      entregas.clear();

      final response = await _transferenciasRepository
          .fetAllEntradasProducts(event.isLoadingDialog);

      if ((response.updateVersion ?? false) == true) {
        emit(NeedUpdateVersionState());
      }

      if (response.code == 200) {
        await db.transferenciaRepository
            .insertEntrada(response.result ?? [], 'entrega');

// U// Usar generadores para procesamiento eficiente
        final productsToInsert =
            _extractProducts(response.result ?? []).toList(growable: false);
        final productsSentToInsert =
            _extractSentProducts(response.result ?? []).toList(growable: false);
        final allBarcodes =
            _extractAllBarcodes(response.result ?? []).toList(growable: false);
        // Enviar la lista agrupada a insertBatchProducts
        await db.productTransferenciaRepository
            .insertarProductoEntrada(productsToInsert, 'entrega');
        //productos de la transferencia enviados
        await db.productTransferenciaRepository
            .insertarProductoEntrada(productsSentToInsert, 'entrega');
        // Enviar la lista agrupada de barcodes de un producto para packing
        await db.barcodesPackagesRepository
            .insertOrUpdateBarcodes(allBarcodes, 'entrega');

        entregas = response.result ?? [];
        entregaProductosBDFilters = response.result ?? [];
        add(FetchAllEntregaDB(true));
        emit(EntregaLoaded(transferenciasDbFilters));
      } else {
        if (response.code == 403) {
          emit(DeviceNotAuthorized());
          return;
        }
        emit(
            EntregaError(response.msg ?? 'Error al cargar las transferencias'));
      }
    } catch (e, s) {
      debugPrint('Error en el fetch de transferencias: $e=>$s');
      // Sin este emit el loading de la lista quedaba pegado para siempre.
      emit(EntregaError('Error al cargar las transferencias'));
    }
  }

  /// Primera página de ubicaciones. Vacía = no hay ubicaciones descargadas.
  void _onLoadLocations(
    LoadLocations event,
    Emitter<TransferenciaState> emit,
  ) async {
    try {
      emit(LoadLocationsLoading());
      selectedAlmacen = '';
      await paginadorUbicaciones.buscar();
      if (ubicacionesFilters.isNotEmpty) {
        emit(LoadLocationsSuccess(ubicacionesFilters));
      } else {
        debugPrint('No se encontraron ubicaciones');
        emit(LoadLocationsFailure('No se encontraron ubicaciones'));
      }
    } catch (e, s) {
      emit(LoadLocationsFailure('Error al cargar las ubicaciones'));
      debugPrint('Error en el fetch de ubicaciones: $e=>$s');
    }
  }

  /// Búsqueda por nombre o barcode en todas las ubicaciones (quita el filtro
  /// de almacén, como antes).
  void _onSearchLocationEvent(
    SearchLocationEvent event,
    Emitter<TransferenciaState> emit,
  ) async {
    try {
      emit(SearchLoading());
      selectedAlmacen = '';
      // Debounce: si llega otra tecla, restartable cierra este emitter.
      if (event.query.isNotEmpty) {
        await Future.delayed(const Duration(milliseconds: 250));
        if (emit.isDone) return;
      }
      final vigente = await paginadorUbicaciones.buscar(query: event.query);
      if (!vigente || emit.isDone) return;
      emit(SearchLocationSuccess(ubicacionesFilters));
    } catch (e, s) {
      debugPrint('Error en el SearchLocationEvent: $e, $s');
      emit(SearchFailure(e.toString()));
    }
  }

  /// Filtro del menú: todas las ubicaciones cuyo almacén contiene el texto
  /// (sin búsqueda por nombre, como antes).
  void _onFilterUbicacionesEvent(
    FilterUbicacionesAlmacenEvent event,
    Emitter<TransferenciaState> emit,
  ) async {
    try {
      emit(FilterUbicacionesLoading());
      final almacen = event.almacen.trim();
      selectedAlmacen = almacen.isEmpty ? '' : event.almacen;
      final vigente = await paginadorUbicaciones.buscar(
        filtro: FiltroUbicaciones(almacenContiene: almacen),
      );
      if (!vigente || emit.isDone) return;
      emit(FilterUbicacionesSuccess(ubicacionesFilters));
    } catch (e, s) {
      debugPrint('Error en el FilterUbicacionesEvent: $e, $s');
      emit(FilterUbicacionesFailure(e.toString()));
    }
  }

  void _onLoadMoreUbicaciones(
    LoadMoreUbicacionesTransferEvent event,
    Emitter<TransferenciaState> emit,
  ) async {
    try {
      if (await paginadorUbicaciones.cargarMas()) {
        emit(SearchLocationSuccess(ubicacionesFilters));
      }
    } catch (e, s) {
      debugPrint('Error en LoadMoreUbicacionesTransferEvent: $e, $s');
    }
  }

  /// Escaneo de ubicación: consulta indexada (sin distinguir mayúsculas).
  Future<ResultUbicaciones?> buscarUbicacionPorBarcode(String codigo) =>
      paginadorUbicaciones.porBarcode(codigo);

  void _onFilterTransferByTypeEvent(
      FilterTransferByTypeEvent event, Emitter<TransferenciaState> emit) {
    try {
      emit(FilterTransferByTypeLoading());

      if (event.type == 'todas') {
        transferenciasDbFilters = transferenciasDB;
      } else {
        transferenciasDbFilters = transferenciasDB.where((item) {
          final name = item.name;
          if (name != null) {
            final parts = name.split('/');
            return parts.length >= 2 && parts[1] == event.type;
          }
          return false;
        }).toList();
      }

      emit(FilterTransferByTypeSuccess(transferenciasDbFilters));
    } catch (e, s) {
      emit(FilterTransferByTypeFailure('Error al filtrar las transferencias'));
      debugPrint('Error en el _onFilterTransferByTypeEvent: $e, $s');
    }
  }

  void _onClearFieldsEvent(
      CleanFieldsEvent event, Emitter<TransferenciaState> emit) {
    currentLocationDest = ResultUbicaciones();
    selectedLocation = currentProduct.locationDestName ?? "";
    locationDestIsOk = false;
    isLocationDestOk = true;
    segundaUnidadController.clear();
    emit((TransferenciaInitial()));
  }

  //metodo para comprobar disponibilidad
  void _onCheckAvailabilityEvent(
      CheckAvailabilityEvent event, Emitter<TransferenciaState> emit) async {
    try {
      emit(CheckAvailabilityLoading());
      final response = await _transferenciasRepository.checkAvailability(
          event.idTransfer, false);

      if (response.code == 200) {
        //*actualizamos la transferencia en nuestra bd
        await db.transferenciaRepository
            .insertEntrada([response.result!], event.type);

        //*obtenemos los mapas de los productos de la transferencia
        List<LineasTransferenciaTrans> productsToInsert =
            response.result!.lineasTransferencia ?? [];

        List<LineasTransferenciaTrans> productsSedToInsert =
            response.result!.lineasTransferenciaEnviadas ?? [];

        List<Barcodes> barcodesToInsert = productsToInsert
            .expand((product) => product.otherBarcodes!)
            .toList();
        //convertir el mapap en una lsita de los otros barcodes de cada producto
        List<Barcodes> otherBarcodesToInsert = productsToInsert
            .expand((product) => product.productPacking!)
            .toList();

        debugPrint('trasnfer productsToInsert: ${productsToInsert.length}');
        debugPrint(
            'trasnfer productsSedToInsert: ${productsSedToInsert.length}');
        debugPrint('trasnfer barcodesToInsert: ${barcodesToInsert.length}');
        debugPrint(
            'trasnfer otherBarcodesToInsert: ${otherBarcodesToInsert.length}');
        // Enviar la lista agrupada a insertBatchProducts
        await db.productTransferenciaRepository
            .insertarProductoEntrada(productsToInsert, event.type);
        //productos de la transferencia enviados
        await db.productTransferenciaRepository
            .insertarProductoEntrada(productsSedToInsert, event.type);

        // Enviar la lista agrupada de barcodes de un producto para packing
        await db.barcodesPackagesRepository
            .insertOrUpdateBarcodes(barcodesToInsert, event.type);
        // Enviar la lista agrupada de otros barcodes de un producto para packing
        await db.barcodesPackagesRepository
            .insertOrUpdateBarcodes(otherBarcodesToInsert, event.type);
        //actualizamos los datos de la transferencia actual
        currentTransferencia = response.result!;
        //actualizamos la lista de transferencias
        transferenciasDB = transferenciasDB
            .map((transfer) =>
                transfer.id == event.idTransfer ? response.result! : transfer)
            .toList();
        //actualizamos la lista de productos obteniendolos
        add(GetPorductsToTransfer(currentTransferencia.id ?? 0));
        emit(CheckAvailabilitySuccess(response.result!, response.msg ?? ""));
      } else {
        emit(CheckAvailabilityFailure(response.msg ?? ""));
      }
    } catch (e, s) {
      emit(CheckAvailabilityFailure('Error al comprobar disponibilidad'));
      debugPrint('Error en el _onCheckAvailabilityEvent: $e, $s');
    }
  }

  //*metodo para filtrar todas las transferencias segun su
  void _onFilterTransferByWarehouse(
      FilterTransferByWarehouse event, Emitter<TransferenciaState> emit) {
    try {
      emit(FilterTransferByWarehouseLoading());

      if (event.warehouseName == 'todas') {
        transferenciasDbFilters = transferenciasDB;
        emit(FilterTransferByWarehouseSuccess(transferenciasDbFilters));
      } else {
        transferenciasDbFilters = transferenciasDB
            .where((element) => element.warehouseName == event.warehouseName)
            .toList();
        emit(FilterTransferByWarehouseSuccess(transferenciasDbFilters));
      }
    } catch (e, s) {
      emit(FilterTransferByWarehouseFailure(
          'Error al filtrar las transferencias'));
      debugPrint('Error en el _onFilterTransferByWarehouse: $e, $s');
    }
  }

  //*meotod para cargar todas las novedades
  void _onLoadAllNovedadesEvent(LoadAllNovedadesTransferEvent event,
      Emitter<TransferenciaState> emit) async {
    try {
      emit(NovedadesTransferLoadingState());
      final response = await getIt<NovedadesCacheService>().getAll();
      novedades = response;
      debugPrint("novedades: ${novedades.length}");
      emit(NovedadesTransferLoadedState(listOfNovedades: novedades));
    } catch (e, s) {
      debugPrint("Error en __onLoadAllNovedadesEvent: $e, $s");
      emit(NovedadesTransferErrorState(e.toString()));
    }
  }

  void getProductFromBd() async {
    final productBD = await db.productTransferenciaRepository.getProductById(
      int.parse(currentProduct.productId),
      currentProduct.idMove ?? 0,
      currentProduct.idTransferencia ?? 0,
    );

    debugPrint("productBD: ${productBD?.toMap()}");
  }

  void _onSendProductToTransfer(
      SendProductToTransfer event, Emitter<TransferenciaState> emit) async {
    try {
      emit(SendProductToTransferLoading());

      // Normalizamos la cantidad a un número real ANTES de armar el request.
      // event.quantity es dynamic y puede llegar null/no-numérico (viene de
      // cantidadFaltante, que puede ser null). Si se enviaba null, Odoo hacía
      // float(None) → "Error interno: float() argument must be a String or a
      // real number, not None type". Abortamos con mensaje claro.
      final num? cantidadEnviar = event.quantity is num
          ? event.quantity as num
          : num.tryParse('${event.quantity}'.replaceAll(',', '.'));
      if (cantidadEnviar == null) {
        emit(SendProductToTransferFailure(
            'Cantidad inválida. Escanea o ingresa la cantidad antes de enviar.'));
        return;
      }

      final userid = await PrefUtils.getUserId();

      //calculamos la fecha de transaccion
      DateTime fechaTransaccion = DateTime.now();
      String fechaFormateada = formatoFecha(fechaTransaccion);
      //agregamos la fecha de transaccion
      await db.productTransferenciaRepository.setFieldTableProductTransfer(
        currentProduct.idTransferencia ?? 0,
        int.parse(currentProduct.productId),
        'date_transaction',
        fechaFormateada,
        currentProduct.idMove ?? 0,
      );

      final productBD = await db.productTransferenciaRepository.getProductById(
        int.parse(currentProduct.productId),
        currentProduct.idMove ?? 0,
        currentProduct.idTransferencia ?? 0,
      );

      String dateInicio = productBD?.dateStart ?? "";
      String dateFin = productBD?.dateEnd ?? "";
      debugPrint("dateInicio: $dateInicio  dateFin: $dateFin");

      //calculamos la diferencia de tiempo
      DateTime dateStart = DateTime.tryParse(dateInicio) ?? DateTime.now();
      DateTime dateEnd = DateTime.tryParse(dateFin) ?? DateTime.now();

      var difference = dateEnd.difference(dateStart);
      int time = difference.inSeconds;

      //lo convertimos en entero
      //actualizamos el tiempo del producto
      await db.productTransferenciaRepository.setFieldTableProductTransfer(
        currentProduct.idTransferencia ?? 0,
        int.parse(currentProduct.productId),
        'time',
        time,
        currentProduct.idMove ?? 0,
      );

      final responseSend = await _transferenciasRepository.sendProductTransfer(
        TransferRequest(
          idTransferencia: currentProduct.idTransferencia ?? 0,
          listItems: [
            ListItem(
              idMove: productBD?.idMove ?? 0,
              idProducto: int.parse(productBD?.productId),
              // tryParse ?? 0: si el producto no maneja lote o la ubicación
              // origen viene null, "null".toString() rompía int.parse y
              // abortaba el envío. 0 es el centinela de "sin lote/ubicación".
              idLote: int.tryParse(productBD!.lotId.toString()) ?? 0,
              idUbicacionOrigen:
                  int.tryParse(productBD.locationId.toString()) ?? 0,
              idUbicacionDestino: currentLocationDest.id ?? 0,
              cantidadEnviada: cantidadEnviar,
              idOperario: userid,
              timeLine: time,
              fechaTransaccion: fechaFormateada,
              observacion: event.isDividio
                  ? 'Cantidad dividida'
                  : productBD.observation == ""
                      ? "Sin novedad"
                      : productBD.observation,
              dividida: event.isDividio,
              quantitySegundaUnidad: event.quantitySegundaUnidad,
            ),
          ],
        ),
        false,
      );

      // El servidor procesó el envío pero la respuesta no se pudo leer: en una
      // línea normal se da por enviada (no hay nada que leer de la respuesta);
      // en una división hace falta el id_move del remanente, así que no se
      // puede crear la línea local (ver rama más abajo).
      // Tras un timeout se consulta al servidor si la línea ya figura enviada.
      var aceptado = responseSend.acceptedButUnreadable;
      String? avisoSinVerificar;
      if (responseSend.outcomeUnknown) {
        final confirmado = await _transferenciasRepository.wasLineSent(
          currentProduct.idTransferencia ?? 0,
          currentProduct.idMove ?? 0,
        );
        if (confirmado == true) {
          aceptado = true;
        } else if (confirmado == null) {
          avisoSinVerificar =
              'No se pudo confirmar si el servidor recibió el envío. '
              'Actualice las transferencias antes de reintentar.';
        }
      }
      final enviadoSinLeer = aceptado && !event.isDividio;

      if (responseSend.result?.code == 200 || enviadoSinLeer) {
        //actualizamos la ubicacion destino del producto

        //asiganmos la ubicacion al producto
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          'location_dest_id',
          currentLocationDest.id ?? 0,
          currentProduct.idMove ?? 0,
        );
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          'location_dest_name',
          currentLocationDest.name ?? "",
          currentProduct.idMove ?? 0,
        );
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          'location_dest_barcode',
          currentLocationDest.barcode ?? "",
          currentProduct.idMove ?? 0,
        );
        if (event.quantitySegundaUnidad > 0) {
          await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            'quantity_segunda_unidad',
            event.quantitySegundaUnidad,
            currentProduct.idMove ?? 0,
          );
        }

        // marcamos tiempo final de sepfaracion
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            "is_done_item",
            1,
            currentProduct.idMove ?? 0);

        if (event.isDividio) {
          //calculamos la cantidad pendiente del producto
          var pendingQuantity =
              (currentProduct.cantidadFaltante - cantidadEnviar);

          //creamos un nuevo producto (duplicado) con la cantidad separada
          final idMoveRemanente =
              responseSend.result?.result?.first.idMove ?? 0;
          await db.productTransferenciaRepository.insertDuplicateProducto(
            currentProduct,
            pendingQuantity,
            idMoveRemanente,
            responseSend.result?.result?.first.idProduct ?? 0,
            currentProduct.type ?? "",
          );
          // El remanente que queda "por hacer" debe verse de primero en la
          // lista (mismo mecanismo usado al fusionar por deshacer).
          priorityIdMoveTransfer = idMoveRemanente;
        }

        locationDestIsOk = false;
        isLocationDestOk = true;

        add(GetPorductsToTransfer(currentProduct.idTransferencia ?? 0));
        emit(SendProductToTransferSuccess());
      } else if (aceptado) {
        // División aceptada por el servidor con respuesta ilegible: NO se
        // revierte el estado local (Odoo ya la aplicó); hay que refrescar las
        // transferencias para traer la línea remanente real.
        add(GetPorductsToTransfer(currentProduct.idTransferencia ?? 0));
        emit(SendProductToTransferFailure(
            'El envío llegó al servidor pero no se pudo confirmar su resultado. '
            'No lo repita: actualice las transferencias (ícono de refrescar) '
            'para ver el estado real.'));
      } else {
        // marcamos tiempo final de sepfaracion
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            "is_separate",
            0,
            currentProduct.idMove ?? 0);
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            "quantity_done",
            0,
            currentProduct.idMove ?? 0);

        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            "is_quantity_is_ok",
            0,
            currentProduct.idMove ?? 0);
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            "is_selected",
            0,
            currentProduct.idMove ?? 0);
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            "product_is_ok",
            0,
            currentProduct.idMove ?? 0);

        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            'location_dest_is_ok',
            0,
            currentProduct.idMove ?? 0);
        //asiganmos la ubicacion al producto
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            'location_dest_id',
            0,
            currentProduct.idMove ?? 0);
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            'location_dest_name',
            "",
            currentProduct.idMove ?? 0);
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
            currentProduct.idTransferencia ?? 0,
            int.parse(currentProduct.productId),
            'location_dest_barcode',
            "",
            currentProduct.idMove ?? 0);

        add(GetPorductsToTransfer(currentProduct.idTransferencia ?? 0));
        // Sin mensaje del servidor (respuesta vacía o ilegible) se avisa
        // igual: antes salía un error en blanco o ninguno.
        final msg = avisoSinVerificar ?? responseSend.result?.msg;
        final itemError = responseSend.result?.result?.firstOrNull?.error;
        emit(
          SendProductToTransferFailure(
            (msg != null && msg.isNotEmpty)
                ? msg
                : (itemError != null && itemError.isNotEmpty)
                ? itemError
                : 'No se pudo enviar el producto. Verifique la conexión e '
                      'intente de nuevo.',
          ),
        );
      }
    } catch (e, s) {
      emit(SendProductToTransferFailure('Error al enviar el producto'));
      debugPrint('Error en el _onSendProductToTransfer: $e, $s');
    }
  }

  //*Metodo para finalizar un producto Split
  void _onFinalizarTransferProductoSplit(FinalizarTransferProductoSplit event,
      Emitter<TransferenciaState> emit) async {
    try {
      emit(FinalizarTransferProductoSplitLoading());

      //marcamos tiempo final de separacion
      await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          "date_end",
          DateTime.now().toString(),
          currentProduct.idMove ?? 0);

      //actualizamso el estado del producto como separado
      await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          "is_separate",
          1,
          currentProduct.idMove ?? 0);

      //marcamos el producto como split
      await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          "is_product_split",
          1,
          currentProduct.idMove ?? 0);

      emit(FinalizarTransferProductoSplitSuccess());
    } catch (e, s) {
      debugPrint('Error al finalizar la recepcion del producto split: $e, $s');
    }
  }

  //*Metodo pra finalizar un producto en transferencia
  void _onFinalizaTransferProducto(
      FinalizarTransferProducto event, Emitter<TransferenciaState> emit) async {
    try {
      emit(FinalizarTransferProductoLoading());
      //marcamos el producto como terminado
      await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          "is_separate",
          1,
          currentProduct.idMove ?? 0);

      //marcamos tiempo final de separacion
      await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          "date_end",
          DateTime.now().toString(),
          currentProduct.idMove ?? 0);
    } catch (e, s) {
      emit(FinalizarTransferProductoFailure(
          'Error al finalizar la recepcion del producto'));
      debugPrint('Error en el _onFinalizarRecepcionProducto: $e, $s');
    }
  }

//metodo para empezar o terminar el tiempo
  void _onStartOrStopTimeTransfer(
      StartOrStopTimeTransfer event, Emitter<TransferenciaState> emit) async {
    try {
      final time = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());

      debugPrint("time : $time");

      if (event.value == "start_time_transfer") {
        await db.transferenciaRepository.setFieldTableTransfer(
          event.idTransfer,
          "start_time_transfer",
          time,
        );

        await db.transferenciaRepository.setFieldTableTransfer(
          event.idTransfer,
          "is_selected",
          1,
        );

        await db.transferenciaRepository.setFieldTableTransfer(
          event.idTransfer,
          "is_started",
          1,
        );
      } else if (event.value == "end_time_transfer") {
        await db.transferenciaRepository.setFieldTableTransfer(
          event.idTransfer,
          "end_time_transfer",
          time,
        );
        await db.transferenciaRepository.setFieldTableTransfer(
          event.idTransfer,
          "is_finish",
          1,
        );
      }

      //hacemos la peticion de mandar el tiempo
      final response = await _transferenciasRepository.sendTime(
        event.idTransfer,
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
      AssignUserToTransfer event, Emitter<TransferenciaState> emit) async {
    try {
      int userId = await PrefUtils.getUserId();
      String nameUser = await PrefUtils.getUserName();

      emit(AssignUserToTransferLoading());
      final response = await _transferenciasRepository.assignUserToTransfer(
        true,
        userId,
        event.transfer.id ?? 0,
      );

      if (response) {
        //actualizamos la tabla entrada:
        await db.transferenciaRepository.setFieldTableTransfer(
          event.transfer.id ?? 0,
          "responsable_id",
          userId,
        );

        await db.transferenciaRepository.setFieldTableTransfer(
          event.transfer.id ?? 0,
          "responsable",
          nameUser,
        );
        await db.transferenciaRepository.setFieldTableTransfer(
          event.transfer.id ?? 0,
          "is_selected",
          1,
        );

        add(StartOrStopTimeTransfer(
          event.transfer.id ?? 0,
          "start_time_transfer",
        ));

        emit(AssignUserToTransferSuccess(
          event.transfer,
        ));
      } else {
        emit(AssignUserToTransferFailure(
            "La recepción ya tiene un responsable asignado"));
      }
    } catch (e, s) {
      emit(AssignUserToTransferFailure('Error al asignar el usuario'));
      debugPrint('Error en el _onAssignUserToOrder: $e, $s');
    }
  }

  //*evento para ver la cantidad
  void _onShowQuantityEvent(
      ShowQuantityEvent event, Emitter<TransferenciaState> emit) {
    try {
      viewQuantity = !viewQuantity;
      emit(ShowQuantityState(viewQuantity));
    } catch (e, s) {
      debugPrint("❌ Error en _onShowQuantityEvent: $e, $s");
    }
  }

  //*metodo para cambiar la cantidad seleccionada
  void _onChangeQuantitySelectedEvent(
      ChangeQuantitySeparate event, Emitter<TransferenciaState> emit) async {
    try {
      if (event.quantity > 0) {
        quantitySelected = event.quantity;
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          event.idTransfer,
          event.productId,
          'quantity_done',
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
      AddQuantitySeparate event, Emitter<TransferenciaState> emit) async {
    try {
      if (quantitySelected > (currentProduct.cantidadFaltante ?? 0)) {
        return;
      } else {
        quantitySelected = quantitySelected + event.quantity;

        await db.productTransferenciaRepository.incremenQtytProductSeparate(
            event.idTransfer, event.productId, event.idMove, event.quantity);

        emit(ChangeQuantitySeparateStateSuccess(quantitySelected));
      }
    } catch (e, s) {
      emit(ChangeQuantitySeparateStateError('Error al aumentar cantidad'));
      debugPrint("❌ Error en el AddQuantitySeparate $e ->$s");
    }
  }

  void _onChangeLocationDestIsOkEvent(ChangeLocationDestIsOkEvent event,
      Emitter<TransferenciaState> emit) async {
    try {
      emit(ChangeLocationDestIsOkStateLoading());
      if (event.locationDestIsOk) {
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          event.idTransfer,
          event.productId,
          'location_dest_is_ok',
          1,
          event.idMove,
        );

        //actualizamos el tiempo del producto
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          currentProduct.idTransferencia ?? 0,
          int.parse(currentProduct.productId),
          'date_end',
          DateTime.now().toString(),
          currentProduct.idMove ?? 0,
        );
        currentLocationDest = event.location;
        selectedLocation = event.location.name ?? "";
      }
      locationDestIsOk = event.locationDestIsOk;

      emit(ChangeLocationDestIsOkState(
        locationDestIsOk,
      ));
    } catch (e, s) {
      emit(ChangeLocationDestIsOkStateError('Error al cambiar la ubicación'));
      debugPrint("❌ Error en el ChangeLocationDestIsOkEvent $e ->$s");
    }
  }

  void _onChangeQuantityIsOkEvent(
      ChangeIsOkQuantity event, Emitter<TransferenciaState> emit) async {
    try {
      if (event.isOk) {
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          event.idTransfer,
          event.productId,
          'is_quantity_is_ok',
          1,
          event.idMove,
        );
      }
      quantityIsOk = event.isOk;
      emit(ChangeQuantityIsOkState(
        quantityIsOk,
      ));
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeIsOkQuantity $e ->$s");
    }
  }

  void _onChangeProductIsOkEvent(
      ChangeProductIsOkEvent event, Emitter<TransferenciaState> emit) async {
    try {
      if (event.productIsOk) {
        //empezamos el tiempo de separacion del producto
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          event.idTransfer,
          event.productId,
          'date_start',
          DateTime.now().toString(),
          event.idMove,
        );

        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          event.idTransfer,
          event.productId,
          'is_quantity_is_ok',
          1,
          event.idMove,
        );

        quantityIsOk = event.productIsOk;
        quantityEdit = event.productIsOk;

        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          event.idTransfer,
          event.productId,
          'product_is_ok',
          1,
          event.idMove,
        );

        // actualizamos la table de transferencias como seleccionada

        await db.transferenciaRepository.setFieldTableTransfer(
          event.idTransfer,
          'is_selected',
          1,
        );
      }
      productIsOk = event.productIsOk;
      emit(ChangeProductIsOkState(
        productIsOk,
      ));
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeProductIsOkEvent $e ->$s");
    }
  }

  void _onValidateFields(
      ValidateFieldsEvent event, Emitter<TransferenciaState> emit) {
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

  void _onChangeLocationIsOkEvent(
      ChangeLocationIsOkEvent event, Emitter<TransferenciaState> emit) async {
    try {
      if (isLocationOk) {
        //ubicacion en true
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          event.idTransfer,
          event.productId,
          'is_location_is_ok',
          1,
          event.idMove,
        );

        //seleccion del proyecto
        await db.productTransferenciaRepository.setFieldTableProductTransfer(
          event.idTransfer,
          event.productId,
          'is_selected',
          1,
          event.idMove,
        );

        // actualizamos la table de transferencias como seleccionada

        await db.transferenciaRepository.setFieldTableTransfer(
          event.idTransfer,
          'is_selected',
          1,
        );

        locationIsOk = true;
        emit(ChangeLocationIsOkState(
          locationIsOk,
        ));
      }
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeLocationIsOkEvent $e ->$s");
    }
  }

  //*metodo para cargar la informacion del producto actual
  void _onFetchPorductTransfer(
      FetchPorductTransfer event, Emitter<TransferenciaState> emit) async {
    try {
      isLocationOk = true;
      isProductOk = true;
      viewQuantity = false;
      isQuantityOk = true;
      isLocationDestOk = true;
      selectedLocation = "";

      emit(FetchPorductTransferLoading());

      // traemos toda la lista de barcodes
      listOfBarcodes.clear();
      debugPrint('listOfBarcodes: ${listOfBarcodes.length}');
      currentProduct = LineasTransferenciaTrans();
      currentProduct = event.product;

      listOfBarcodes = await db.barcodesPackagesRepository
          .getBarcodesProductTransfer(currentProduct.idTransferencia ?? 0,
              int.parse(currentProduct.productId), 'transfer');

      //cargamos la informacion de las variables de validacion
      locationIsOk = currentProduct.isLocationIsOk == 1 ? true : false;
      productIsOk = currentProduct.productIsOk == 1 ? true : false;
      quantityIsOk = currentProduct.isQuantityIsOk == 1 ? true : false;
      quantityEdit = currentProduct.isQuantityIsOk == 1 ? true : false;
      // sincronizamos con el valor persistido del producto; si no se hace,
      // un producto anterior que se haya quedado con locationDestIsOk=true
      // (p.ej. por la carrera descrita abajo) deja ese flag "pegado" para
      // el siguiente producto y el paso de ubicación destino nunca se activa.
      locationDestIsOk = currentProduct.locationDestIsOk == 1 ||
          currentProduct.locationDestIsOk == true;
      quantitySelected = currentProduct.isProductSplit == 1
          ? 0
          : currentProduct.quantityDone ?? 0;

      selectedLocation = currentProduct.locationDestName ?? '';

      //llamamos los productos de esa entrada
      products();
      getPosicions();
      //cargamos la configuracion del usuario

      emit(FetchPorductTransferSuccess(currentProduct));
    } catch (e, s) {
      emit(FetchPorductTransferFailure('Error al obtener el producto'));
      debugPrint('Error en el _onFetchPorductOrder: $e, $s');
    }
  }

  void getPosicions() {
    try {
      // Usar un Set para evitar duplicados automáticamente
      Set<String> positionsSet = {};
      // Usamos un filtro para no tener que comprobar locationId en cada iteración
      for (var product in listProductsTransfer) {
        // Solo añadimos locationId si no es nulo ni vacío
        String location = product.locationName ?? '';
        if (location.isNotEmpty) {
          positionsSet.add(location);
        }
      }

      // Convertimos el Set a lista si es necesario
      positionsOrigen = positionsSet.toList();
    } catch (e, s) {
      debugPrint("❌ Error en getPosicions: $e -> $s");
    }
  }

  void products() {
    try {
      // Usamos un Set para evitar duplicados y mejorar el rendimiento de búsqueda
      Set<String> productIdsSet = {};
      // Recorremos los productos del batch
      for (var product in listProductsTransfer) {
        // Validamos que el productId no sea nulo y lo convertimos a String
        if (product.productId != null && product.isSeparate != 1) {
          productIdsSet.add(product.productName.toString());
        }
      }
      // Asignamos el Set a la lista, si es necesario
      listOfProductsName = productIdsSet.toList();
    } catch (e, s) {
      debugPrint("❌ Error en el products $e ->$s");
    }
  }

  //*metodo para obtener los productos de una entrada por id
  void _onGetProductsToTransfer(
      GetPorductsToTransfer event, Emitter<TransferenciaState> emit) async {
    try {
      emit(GetProductsToTransferLoading());
      final response = await db.productTransferenciaRepository
          .getProductsByTrasnferId(event.idTransfer);

      listProductsTransfer = [];
      listProductsTransfer = response;

      // Deja primero la línea recién fusionada (deshacer) o el remanente
      // recién creado (split), para que el usuario la vea de inmediato.
      if (priorityIdMoveTransfer != null) {
        final idx = listProductsTransfer
            .indexWhere((p) => p.idMove == priorityIdMoveTransfer);
        if (idx > 0) {
          final item = listProductsTransfer.removeAt(idx);
          listProductsTransfer.insert(0, item);
        }
        priorityIdMoveTransfer = null;
      }

      debugPrint('listProductsTransfer: ${listProductsTransfer.length}');

      listAllOfBarcodes.clear();
      final responseBarcodes = await db.barcodesPackagesRepository
          .getBarcodesByBatchIdAndType(event.idTransfer, 'transfer');

      if (responseBarcodes != null && responseBarcodes is List) {
        listAllOfBarcodes = responseBarcodes;
      }

      debugPrint('listAllOfBarcodes: ${listAllOfBarcodes.length}');

//procedemos a obtener los barcodes de la transferencia

      emit(GetProductsToTransferSuccess(listProductsTransfer));
    } catch (e, s) {
      debugPrint('Error en el _onGetProductsToTrasnfer: $e, $s');
    }
  }

  void _onLoadConfigurationsUserEvent(LoadConfigurationsUserTransfer event,
      Emitter<TransferenciaState> emit) async {
    try {
      int userId = await PrefUtils.getUserId();
      final response =
          await getIt<ConfiguracionCacheService>().getConfiguration(userId);

      if (response != null) {
        configurations = response;
        emit(ConfigurationLoadedOrder(response));
      } else {
        emit(ConfigurationErrorOrder('Error al cargar configuraciones'));
      }
    } catch (e, s) {
      emit(ConfigurationErrorOrder(e.toString()));
      debugPrint('Error en LoadConfigurationsUserPack.dart: $e =>$s');
    }
  }

  //metodo para buscar una transferencia
  void _onSearchOrderEvent(
      SearchTransferEvent event, Emitter<TransferenciaState> emit) async {
    try {
      final query = event.query.toLowerCase();
      if (query.isNotEmpty) {
        if (event.type == 'transfer') {
          transferenciasDbFilters = transferenciasDB
              .where((element) =>
                  element.name!.toLowerCase().contains(query) ||
                  element.origin!.toLowerCase().contains(query) ||
                  element.proveedor!.toLowerCase().contains(query) ||
                  element.backorderName!.toLowerCase().contains(query))
              .toList();
        } else if (event.type == 'entrega') {
          entregaProductosBDFilters = entregaProductosDB
              .where((element) =>
                  element.name!.toLowerCase().contains(query) ||
                  element.origin!.toLowerCase().contains(query) ||
                  element.proveedor!.toLowerCase().contains(query) ||
                  element.backorderName!.toLowerCase().contains(query))
              .toList();
        }
      } else {
        if (event.type == 'transfer') {
          transferenciasDbFilters = transferenciasDB;
        } else if (event.type == 'entrega') {
          entregaProductosBDFilters = entregaProductosDB;
        }
      }
      emit(SearchTransferenciasSuccess(transferenciasDbFilters));
    } catch (e, s) {
      debugPrint('Error en el fetch de transferencias: $e=>$s');
    }
  }

  //metodo para obtener todas las transferencias de la base de datos

  void _onfetchTransferenciasDB(
      FetchAllTransferenciasDB event, Emitter<TransferenciaState> emit) async {
    try {
      emit(TransferenciaLoadingBD());

      transferenciasDB.clear();
      transferenciasDbFilters.clear();
      final response =
          await db.transferenciaRepository.getAllTransferencias('transfer');

      if (response.isNotEmpty) {
        transferenciasDB = response;
        transferenciasDbFilters = response;

        tiposTransferencia = obtenerTiposTransferencia(transferenciasDbFilters);
        debugPrint('tiposTransferencia: $tiposTransferencia');
        emit(TransferenciaBDLoaded(
            transferenciasDbFilters, event.isLoadingDialog));
        //cargamos novedades y ubicaciones
      } else {
        emit(TransferenciaBDLoaded([], event.isLoadingDialog));
      }
    } catch (e, s) {
      debugPrint('Error en el fetch de transferencias: $e=>$s');
    }
  }

  List<String> obtenerTiposTransferencia(
      List<ResultTransFerencias> transferencias) {
    final Set<String> tipos = {};

    final RegExp regExp = RegExp(r'^.*?/([^/]+)/');

    for (final t in transferencias) {
      final name = t.name;
      if (name != null) {
        final match = regExp.firstMatch(name);
        if (match != null && match.groupCount >= 1) {
          tipos.add(match.group(1)!);
        }
      }
    }

    return tipos.toList();
  }

  //metodo para cargar la transferencia actual
  _oncurrentTransferencia(
      CurrentTransferencia event, Emitter<TransferenciaState> emit) async {
    try {
      emit(CurrentTransferenciaLoading());
      currentTransferencia = ResultTransFerencias();

      final responseTransfer = await db.transferenciaRepository
          .getTransferenciaById(event.trasnferencia.id ?? 0);
      currentTransferencia = responseTransfer ?? ResultTransFerencias();
      emit(CurrentTransferenciaLoaded());
    } catch (e, s) {
      debugPrint('Error en el fetch de transferencias: $e=>$s');
    }
  }

  //metodo para traer todas las transferencias
  _onfetchTransferencias(
      FetchAllTransferencias event, Emitter<TransferenciaState> emit) async {
    try {
      emit(TransferenciaLoading());
      transferenciasDbFilters.clear();
      transferencias.clear();
      final response = await _transferenciasRepository
          .fetAllTransferencias(event.isLoadingDialog);

      if ((response.updateVersion ?? false) == true) {
        emit(NeedUpdateVersionState());
      }

      if (response.code == 200) {
        await db.transferenciaRepository
            .insertEntrada(response.result ?? [], 'transfer');

// U// Usar generadores para procesamiento eficiente
        final productsToInsert =
            _extractProducts(response.result ?? []).toList(growable: false);
        final productsSentToInsert =
            _extractSentProducts(response.result ?? []).toList(growable: false);
        final allBarcodes =
            _extractAllBarcodes(response.result ?? []).toList(growable: false);
        debugPrint('transfer productsToInsert: ${productsToInsert.length}');
        // Enviar la lista agrupada a insertBatchProducts
        await db.productTransferenciaRepository
            .insertarProductoEntrada(productsToInsert, 'transfer');
        //productos de la transferencia enviados
        await db.productTransferenciaRepository
            .insertarProductoEntrada(productsSentToInsert, 'transfer');
        // Enviar la lista agrupada de barcodes de un producto para packing
        await db.barcodesPackagesRepository
            .insertOrUpdateBarcodes(allBarcodes, 'transfer');

        transferencias = response.result ?? [];
        transferenciasDbFilters = response.result ?? [];
        add(FetchAllTransferenciasDB(true));
        emit(TransferenciaLoaded(transferenciasDbFilters));
      } else {
        if (response.code == 403) {
          emit(DeviceNotAuthorized());
          return;
        }
        emit(TransferenciaError(
            response.msg ?? 'Error al cargar las transferencias'));
      }
    } catch (e, s) {
      debugPrint('Error en el fetch de transferencias: $e=>$s');
      // Sin este emit el loading de la lista quedaba pegado para siempre.
      emit(TransferenciaError('Error al cargar las transferencias'));
    }
  }

  void getProductsAll() async {
    final response = await db.productTransferenciaRepository.getAllProducts();
    debugPrint("response: ${response.length}");
  }

  // Generador para productos normales
  Iterable<LineasTransferenciaTrans> _extractProducts(
      List<ResultTransFerencias> response) sync* {
    for (final batch in response) {
      if (batch.lineasTransferencia != null) {
        yield* batch.lineasTransferencia!;
      }
    }
  }

// Generador para productos enviados
  Iterable<LineasTransferenciaTrans> _extractSentProducts(
      List<ResultTransFerencias> response) sync* {
    for (final batch in response) {
      if (batch.lineasTransferenciaEnviadas != null) {
        yield* batch.lineasTransferenciaEnviadas!;
      }
    }
  }

// Generador para todos los códigos de barras
  Iterable<Barcodes> _extractAllBarcodes(
      List<ResultTransFerencias> response) sync* {
    for (final batch in response) {
      if (batch.lineasTransferencia != null) {
        for (final product in batch.lineasTransferencia!) {
          if (product.otherBarcodes != null) {
            yield* product.otherBarcodes!;
          }
          if (product.productPacking != null) {
            yield* product.productPacking!;
          }
        }
      }
    }
  }
}
