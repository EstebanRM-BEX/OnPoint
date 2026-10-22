// ignore_for_file: unnecessary_null_comparison, unnecessary_type_check, avoid_print, prefer_is_empty, use_build_context_synchronously, prefer_if_null_operators

import 'dart:async';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/features/user/data/models/user_configuration_model.dart';
import 'package:wms_app/core/utils/formats_utils.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/user/domain/entities/user_novelty.dart';
import 'package:wms_app/core/services/configuracion_cache_service.dart';
import 'package:wms_app/core/services/novedades_cache_service.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/features/inventario/domain/usecases/get_url_imagen_producto.dart';
import 'package:wms_app/src/presentation/views/wms_picking/data/wms_picking_repository.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/BatchWithProducts_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/item_picking_request.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/product_template_model.dart';
import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/material.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/submeuelle_model.dart';
import 'package:wms_app/core/bloc/safe_bloc_mixin.dart';

part 'batch_event.dart';
part 'batch_state.dart';

class BatchBloc extends Bloc<BatchEvent, BatchState> with SafeBlocMixin<BatchEvent, BatchState> {
  //variable para el type de picking
  String typePicking = '';

  List<ProductsBatch> listOfProductsBatch = [];
  List<ProductsBatch> filteredProducts = [];
  List<ProductsBatch> listOfProductsBatchDB = [];
  List<Barcodes> listOfBarcodes = [];

  //*valores de scanvalue

  String scannedValue1 = '';
  String scannedValue2 = '';
  String scannedValue3 = '';
  String scannedValue4 = '';
  String scannedValue5 = '';

  // //*validaciones de campos del estado de la vista
  bool isLocationOk = true;
  bool isProductOk = true;
  bool isLocationDestOk = true;
  bool isQuantityOk = true;

  bool _isProcessing = false; // Bandera para controlar el estado del proceso
  bool isProcessing = false; // Bandera para controlar el estado del proceso

  //variable de apoyo
  bool isSearch = true;

  //*controller para la busqueda
  TextEditingController searchController = TextEditingController();

  //*controller para editarProducto
  TextEditingController editProductController = TextEditingController();

  //*batch con productos
  BatchWithProducts batchWithProducts = BatchWithProducts();

  //*producto en posicion actual
  ProductsBatch currentProduct = ProductsBatch();

  //*variables para validar
  bool locationIsOk = false;
  bool productIsOk = false;
  bool locationDestIsOk = false;
  bool quantityIsOk = false;

  String oldLocation = '';

  DataBaseSqlite db = DataBaseSqlite();
  WmsPickingRepository repository = WmsPickingRepository();

  //*conectividad: para el modo offline y el reenvío automático de pendientes
  final NetworkInfo _networkInfo = getIt<NetworkInfo>();
  StreamSubscription<ConnectionStatus>? _networkSubscription;
  bool _isSyncingPending = false;

  //*lista de novedades de separacion

  String selectedNovedad = '';

  //configuracion del usuario //permisos
  UserConfigurationModel configurations = UserConfigurationModel();

  dynamic quantitySelected = 0;

  //*lista de todas las pocisiones de los productos del batchs
  List<String> positionsOrigen = [];

  //*lista de muelles
  List<String> muelles = [];
  List<String> listOfProductsName = [];
  List<Muelles> submuelles = [];

  Muelles subMuelleSelected = Muelles();

  //*lista de novedades
  List<Novedad> novedades = [];

  bool isPdaZebra = false;
  bool isKeyboardVisible = false;

  bool viewQuantity = false;

  //*indice del producto actual
  int index = 0;

  //repositorio de inventario

  BatchBloc() : super(BatchInitial()) {
    on<LoadConfigurationsUser>(_onLoadConfigurationsUserEvent);

    //* empezar el tiempo de separacion
    on<StartTimePick>(_onStartTimePickEvent);
    //* terminar el tiempo de separacion
    on<EndTimePick>(_onEndTimePickEvent);

    // //* Buscar un producto en un lote en SQLite
    on<SearchProductsBatchEvent>(_onSearchBacthEvent);
    // //* Limpiar la búsqueda
    on<ClearSearchProudctsBatchEvent>(_onClearSearchEvent);
    // //* Cargar los productos de un batch desde SQLite
    on<FetchBatchWithProductsEvent>(_onFetchBatchWithProductsEvent);

    //*cambiar el estado de las variables
    on<ChangeLocationIsOkEvent>(_onChangeLocationIsOkEvent);
    on<ChangeLocationDestIsOkEvent>(_onChangeLocationDestIsOkEvent);
    on<ChangeProductIsOkEvent>(_onChangeProductIsOkEvent);
    on<ChangeIsOkQuantity>(_onChangeQuantityIsOkEvent);
    //*cambiar el producto actual
    on<ChangeCurrentProduct>(_onChangeCurrentProduct, transformer: droppable());

    on<SelectNovedadEvent>(_onSelectNovedadEvent);

    on<ValidateFieldsEvent>(_onValidateFields);

    on<LoadDataInfoEvent>(_onLoadDataInfoEvent);

    //*evento para cambiar la cantidad seleccionada
    on<ChangeQuantitySeparate>(_onChangeQuantitySelectedEvent);
    on<AddQuantitySeparate>(_onAddQuantitySeparateEvent);
    //*evento para finalizar la separacion
    on<PickingOkEvent>(_onPickingOkEvent);
    //*evento para dejar pendiente la separacion
    on<ProductPendingEvent>(_onPickingPendingEvent);
    //*evento para reenviar productos guardados sin conexion
    on<SyncPendingProductsEvent>(_onSyncPendingProductsEvent);

    //*al recuperar conexion, reenviamos automaticamente los pendientes
    _networkSubscription = _networkInfo.onStatusChanged.listen((status) {
      if (status == ConnectionStatus.online && typePicking.isNotEmpty) {
        add(SyncPendingProductsEvent(typePicking));
      }
    });

    //*evento para editar un producto
    on<LoadProductEditEvent>(_onEditProductEvent);
    //*evento para enviar un producto a odoo editado
    on<SendProductEditOdooEvent>(_onSendProductEditOdooEvent);

    //*evento para asignar el submuelle
    on<AssignSubmuelleEvent>(_onAssignSubmuelleEvent);

    //*evento para obtener la informacion del dispositivo
    on<LoadInfoDeviceEvent>(_onLoadInfoDevicesEvent);
    //*evento para obtener todas las novedades
    on<LoadAllNovedadesEvent>(_onLoadAllNovedadesEvent);
    add(LoadAllNovedadesEvent());
    //*evento para seleccionar un submuelle
    on<SelectedSubMuelleEvent>(_onSelectecSubMuelle);
    //*evento para obtener los barcodes de un producto por paquete
    on<FetchBarcodesProductEvent>(_onFetchBarcodesProductEvent);
    //*evento para reiniciar los valores
    on<ResetValuesEvent>(_onResetValuesEvent);
    //*evento para enviar un producto a odoo
    on<SendProductOdooEvent>(_onSendProductOdooEvent);
    //*metodo para establecer un proceso en ejecucion
    on<SetIsProcessingEvent>(_onSetIsProcessingEvent);

    //*evento para ver la cantidad
    on<ShowQuantityEvent>(_onShowQuantityEvent);

    //evento par aobtener todos los muelles disponibles
    on<FetchMuellesEvent>(_onFetchMuellesEvent, transformer: droppable());

    //*evento para cargar un producto seleccionado
    on<LoadSelectedProductEvent>(_onLoadSelectedProductEvent);
    on<ViewProductImageEvent>(_onViewProductImageEvent);
  }

  void _onViewProductImageEvent(
      ViewProductImageEvent event, Emitter<BatchState> emit) async {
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

  //metodo para cargar un producto seleccionado
  void _onLoadSelectedProductEvent(
      LoadSelectedProductEvent event, Emitter<BatchState> emit) {
    try {
      //pasmos a limpiar la busqueda
      add(ClearSearchProudctsBatchEvent(event.type));

      currentProduct = event.selectedProduct;
      quantitySelected = currentProduct.quantitySeparate ?? 0;
      add(FetchBarcodesProductEvent());
      emit(LoadSelectedProductState(currentProduct));
    } catch (e, s) {
      debugPrint("❌ Error en _onLoadSelectedProductEvent: $e -> $s");
    }
  }

  //*evento para obtener todos los muelles disponibles
  void _onFetchMuellesEvent(
      FetchMuellesEvent event, Emitter<BatchState> emit) async {
    try {
      emit(MuellesLoadingState());
      submuelles.clear();
      final response = await repository.getmuelles(false);
      if (response != null) {
        // Filtramos los muelles
        submuelles = response
            .where((muelle) =>
                muelle.locationId == batchWithProducts.batch?.idMuelle)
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

  //*evento para empezar el tiempo de separacion
  void _onStartTimePickEvent(
      StartTimePick event, Emitter<BatchState> emit) async {
    try {
      DateFormat formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
      String formattedDate = formatter.format(event.time);
      final userid = await PrefUtils.getUserId();

      await repository.timePickingUser(
        event.batchId,
        formattedDate,
        'start_time_batch_user',
        'start_time',
        userid,
      );
      final responseTimeBatch = await repository.timePickingBatch(event.batchId,
          formattedDate, 'update_start_time', 'start_time_pick', 'start_time');

      if (responseTimeBatch) {
        await db.batchPickingRepository
            .startStopwatchBatch(event.batchId, formattedDate, event.type);
        emit(TimeSeparateSuccess(formattedDate));
      } else {
        emit(TimeSeparateError('Error al iniciar el tiempo de separacion'));
      }
    } catch (e, s) {
      debugPrint("❌ Error en _onStartTimePickEvent: $e, $s");
    }
  }

  void _onEndTimePickEvent(EndTimePick event, Emitter<BatchState> emit) async {
    try {
      DateFormat formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
      String formattedDate = formatter.format(event.time);
      final userid = await PrefUtils.getUserId();

      await repository.timePickingUser(
        event.batchId,
        formattedDate,
        'end_time_batch_user',
        'end_time',
        userid,
      );

      final responseTimeBatch = await repository.timePickingBatch(event.batchId,
          formattedDate, 'update_end_time', 'end_time_pick', 'end_time');

      if (responseTimeBatch) {
        await db.batchPickingRepository
            .endStopwatchBatch(event.batchId, formattedDate, typePicking);
        emit(TimeSeparateSuccess(formattedDate));
      } else {
        emit(TimeSeparateError('Error al terminar el tiempo de separacion'));
      }
    } catch (e, s) {
      debugPrint("❌ Error en _onStartTimePickEvent: $e, $s");
    }
  }

  //*evento para establecer un proceso en ejecucion
  void _onSetIsProcessingEvent(
      SetIsProcessingEvent event, Emitter<BatchState> emit) {
    try {
      isProcessing = event.isProcessing;
      emit(SetIsProcessingState(isProcessing));
    } catch (e, s) {
      debugPrint("❌ Error en _onSetIsProcessingEvent: $e, $s");
    }
  }

  //*evento para ver la cantidad
  void _onShowQuantityEvent(ShowQuantityEvent event, Emitter<BatchState> emit) {
    try {
      viewQuantity = !viewQuantity;
      emit(ShowQuantityState(viewQuantity));
    } catch (e, s) {
      debugPrint("❌ Error en _onShowQuantityEvent: $e, $s");
    }
  }

  void _onSendProductOdooEvent(
      SendProductOdooEvent event, Emitter<BatchState> emit) async {
    if (_isProcessing) {
      // Si ya está en proceso, no ejecutamos nada
      return;
    }

    try {
      _isProcessing = true; // Activar la bandera para evitar duplicados
      emit(SendProductOdooLoading());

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

      final userid = await PrefUtils.getUserId();
      final response = await repository.sendPicking(
        idBatch: event.product.batchId ?? 0,
        tipoPicking: event.type,
        timeTotal: secondsDifference,
        cantItemsSeparados: batchWithProducts.batch?.productSeparateQty ?? 0,
        listItem: [
          Item(
            idMove: event.product.idMove ?? 0,
            // idMove: 0,
            productId: event.product.idProduct ?? 0,
            lote: event.product.lotId ?? '',
            cantidad: event.product.quantitySeparate ?? 0,
            novedad: event.product.observation == ""
                ? 'Sin novedad'
                : event.product.observation ?? '',
            timeLine: event.product.timeSeparate == null
                ? 30.0
                : event.product.timeSeparate.toDouble(),
            muelle: event.product.muelleId ?? 0,
            idOperario: userid,
            fechaTransaccion: fechaNaive(event.product.fechaTransaccion,
                fallback: dateTimeActuality),
          ),
        ],
      );

      if (response.result?.code == 200) {
        // Recorrer todos los resultados de la respuesta
        await db.setFieldTableBatchProducts(
          event.product.batchId ?? 0,
          event.product.idProduct ?? 0,
          'is_send_odoo',
          1,
          event.product.idMove ?? 0,
          event.type,
        );

        final response = await DataBaseSqlite()
            .getBatchWithProducts(batchWithProducts.batch?.id ?? 0, event.type);
        final List<ProductsBatch> products = response!.products!
            .where((product) =>
                product.quantitySeparate != product.quantity ||
                product.isSendOdoo == 0)
            .toList();
        batchWithProducts.products = response.products;
        filteredProducts.clear();
        filteredProducts.addAll(products);

        emit(SendProductOdooSuccess());
      } else {
        // Elementos que no se pudieron enviar a Odoo

        //marcamos el producto como no enviado a odoo
        await db.setFieldTableBatchProducts(
          event.product.batchId ?? 0,
          event.product.idProduct ?? 0,
          'is_send_odoo',
          null,
          event.product.idMove ?? 0,
          event.type,
        );
//marcamos el producto como no separado
        await db.setFieldTableBatchProducts(
          event.product.batchId ?? 0,
          event.product.idProduct ?? 0,
          'is_separate',
          0,
          event.product.idMove ?? 0,
          event.type,
        );

        // //volvemos a dejar la cantidad en 0
        // await db.setFieldTableBatchProducts(
        //   event.product.batchId ?? 0,
        //   event.product.idProduct ?? 0,
        //   'quantity_separate',
        //   0,
        //   event.product.idMove ?? 0,
        //   event.type,
        // );

        emit(SendProductOdooError(
            response.result?.msg ?? 'Error al enviar a wms'));
      }
    } catch (e, s) {
      emit(SendProductOdooError(s.toString()));
      debugPrint("❌ Error en el SendProductOdooEvent: $e ->$s");
    } finally {
      _isProcessing =
          false; // Resetear la bandera una vez que el proceso termine
    }
  }

  //*evento para reiniciar los valores
  void _onResetValuesEvent(ResetValuesEvent event, Emitter<BatchState> emit) {
    listOfProductsBatch.clear();
    filteredProducts.clear();
    listOfProductsBatchDB.clear();
    listOfBarcodes.clear();
    currentProduct = ProductsBatch();
    oldLocation = '';
    searchController.clear();
    editProductController.clear();
    batchWithProducts = BatchWithProducts();
    positionsOrigen.clear();
    muelles.clear();
    listOfProductsName.clear();
    submuelles.clear();
    subMuelleSelected = Muelles();
    selectedNovedad = '';
    quantitySelected = 0;
    isSearch = true;
    isKeyboardVisible = false;

    index = 0;
    scannedValue1 = '';
    scannedValue2 = '';
    scannedValue3 = '';
    scannedValue4 = '';
    viewQuantity = false;
    isProcessing = false;
    _isProcessing = false;

    isLocationOk = true;
    isProductOk = true;
    isLocationDestOk = true;
    isQuantityOk = true;

    emit(BatchInitial());
  }

  //*evento para obtener los barcodes de un producto por paquete
  void _onFetchBarcodesProductEvent(
      FetchBarcodesProductEvent event, Emitter<BatchState> emit) async {
    try {
      debugPrint(
          "🔍 Obteniendo códigos de barras para el producto ID: ${currentProduct.idProduct} en el batch ID: ${batchWithProducts.batch?.id}");
      listOfBarcodes.clear();

      final responseList = await db.barcodesPackagesRepository.getAllBarcodes();

      debugPrint("responseList: ${responseList.length}");

      listOfBarcodes = await db.barcodesPackagesRepository.getBarcodesProduct(
          batchWithProducts.batch?.id ?? 0,
          currentProduct.idProduct ?? 0,
          currentProduct.idMove ?? 0,
          'batch');
      debugPrint("listOfBarcodes: ${listOfBarcodes.length}");
    } catch (e, s) {
      debugPrint("❌ Error en _onFetchBarcodesProductEvent: $e, $s");
    }
    emit(BarcodesProductLoadedState(listOfBarcodes: listOfBarcodes));
  }

//*evento para seleccionar un submuelle
  void _onSelectecSubMuelle(
      SelectedSubMuelleEvent event, Emitter<BatchState> emit) {
    try {
      subMuelleSelected = Muelles();
      subMuelleSelected = event.subMuelleSlected;
      emit(SelectSubMuelle(subMuelleSelected));
    } catch (e, s) {
      debugPrint("❌ Error bloc selectedSubMuelle $e -> $s");
    }
  }

//*evento para obtener todas las novedades
  void _onLoadAllNovedadesEvent(
      LoadAllNovedadesEvent event, Emitter<BatchState> emit) async {
    try {
      final response = await getIt<NovedadesCacheService>().getAll();
      novedades = response;
      debugPrint("novedades: ${novedades.length}");
      emit(NovedadesLoadedState(listOfNovedades: novedades));
    } catch (e, s) {
      debugPrint("❌ Error en __onLoadAllNovedadesEvent: $e, $s");
    }
  }

  //*evento para obtener la informacion del dispositivo
  void _onLoadInfoDevicesEvent(
      LoadInfoDeviceEvent event, Emitter<BatchState> emit) async {
    emit(BatchInitial());
    try {
      //cargamos la informacion del dispositivo
      DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();
      AndroidDeviceInfo androidInfo = await deviceInfoPlugin.androidInfo;
      isPdaZebra = androidInfo.manufacturer.contains('Zebra');
      emit(InfoDeviceLoadedState());
    } catch (e, s) {
      debugPrint('❌ Error en LoadInfoDeviceEvent : $e =>$s');
    }
  }

  //* evento para cargar la configuracion del usuario
  void _onLoadConfigurationsUserEvent(
      LoadConfigurationsUser event, Emitter<BatchState> emit) async {
    try {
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

  void _onAssignSubmuelleEvent(
      AssignSubmuelleEvent event, Emitter<BatchState> emit) async {
    try {
      //realizamos la peticion para ocupar el muelle
      final responseMuele = await repository.ocuparMuelle(
          idMuelle: event.muelle.id ?? 0, isFull: event.isOccupied);

      if (responseMuele.result?.code != 200) {
        emit(SubMuelleOcupadoError(responseMuele.result?.msg ?? ''));
        return;
      }

      // Primero, actualizamos la base de datos para todos los productos
      for (var product in event.productsSeparate) {
        await db.setFieldTableBatchProducts(
            product.batchId ?? 0,
            product.idProduct ?? 0,
            'is_muelle',
            1,
            product.idMove ?? 0,
            event.type);

        // Actualizamos el muelle del producto
        await db.setFieldTableBatchProducts(
            product.batchId ?? 0,
            product.idProduct ?? 0,
            'muelle_id',
            event.muelle.id ?? 0,
            product.idMove ?? 0,
            event.type);

        // Actualizamos el nombre del muelle del producto
        await db.setFieldStringTableBatchProducts(
            product.batchId ?? 0,
            product.idProduct ?? 0,
            'location_dest_id',
            event.muelle.completeName ?? '',
            product.idMove ?? 0,
            event.type);

        //actualizamos el id del muelle del producto
        await db.setFieldTableBatchProducts(
            product.batchId ?? 0,
            product.idProduct ?? 0,
            'id_location_dest',
            event.muelle.id ?? 0,
            product.idMove ?? 0,
            event.type);

        //Actualizamos el barcode del muelle del producto
        await db.setFieldStringTableBatchProducts(
            product.batchId ?? 0,
            product.idProduct ?? 0,
            'barcode_location_dest',
            event.muelle.barcode ?? '',
            product.idMove ?? 0,
            event.type);
      }

      // Después, enviamos la petición a Odoo con todos los productos en una sola vez

      List<Item> itemsToSend = [];
      for (var product in event.productsSeparate) {
        // Traemos el tiempo de inicio de separación del producto desde la base de datos

        final userid = await PrefUtils.getUserId();

        DateTime fechaTransaccion = DateTime.now();

        // Creamos los Item a enviar
        itemsToSend.add(Item(
          idMove: product.idMove ?? 0,
          productId: product.idProduct ?? 0,
          lote: product.lotId ?? '',
          cantidad: (product.quantitySeparate ?? 0) > (product.quantity)
              ? product.quantity
              : product.quantitySeparate ?? 0,
          novedad: product.observation == ""
              ? 'Sin novedad'
              : product.observation ?? '',
          timeLine: product.timeSeparate == null
              ? 30.0
              : product.timeSeparate.toDouble(),
          muelle: event.muelle.id ?? 0,
          idOperario: userid,
          fechaTransaccion: fechaNaive(product.fechaTransaccion,
              fallback: fechaTransaccion),
        ));
      }

      // Enviamos la lista completa de items
      final response = await repository.sendPicking(
        tipoPicking: event.type,
        idBatch: event.productsSeparate[0].batchId ?? 0,
        timeTotal: 0.0,
        cantItemsSeparados: batchWithProducts.batch?.productSeparateQty ?? 0,
        listItem: itemsToSend, // Enviamos todos los productos
      );

      if (response.result?.code == 200) {
        add(FetchBatchWithProductsEvent(
            event.productsSeparate[0].batchId ?? 0, event.type));
        emit(SubMuelleEditSusses(
            '(${response.result?.result?.length ?? 0}) productos agregados al submuelle:\n' // Doble salto o dos puntos
            '${event.muelle.completeName}\n' // Nombre en su propia línea
            'correctamente'));
      } else {
        emit(SubMuelleEditFail('Error al asignar el submuelle'));
      }
    } catch (e, s) {
      emit(SubMuelleEditFail('Error al asignar el submuelle'));
      debugPrint("❌ Error en el AssignSubmuelleEvent :$s ->$s");
    }
  }

  //*evento para enviar un producto a odoo editado
  void _onSendProductEditOdooEvent(
      SendProductEditOdooEvent event, Emitter<BatchState> emit) async {
    try {
      emit(LoadingSendProductEdit());

      final (success, errorMessage) = await sendProuctEditOdoo(
        event.product,
        event.cantidad,
        event.type,
      );
      if (success) {
        final response = await DataBaseSqlite()
            .getBatchWithProducts(batchWithProducts.batch?.id ?? 0, event.type);
        final List<ProductsBatch> products = response!.products!
            .where((product) => product.quantitySeparate != product.quantity)
            .toList();
        batchWithProducts.products = response.products;
        filteredProducts.clear();
        filteredProducts.addAll(products);
        emit(ProductEditOk());
      } else {
        emit(ProductEditError(errorMessage));
      }
    } catch (e, s) {
      debugPrint("❌ Error en el SendProductEditOdooEvent :$e->$s");
      emit(ProductEditError('Error al enviar el producto'));
    }
  }

  //*evento para editar un producto
  void _onEditProductEvent(
      LoadProductEditEvent event, Emitter<BatchState> emit) async {
    try {
      final response = await DataBaseSqlite()
          .getBatchWithProducts(batchWithProducts.batch?.id ?? 0, event.type);
      if (response?.products?.isEmpty == true) {
        emit(ProductEditError('No hay productos para editar'));
        return;
      }
      final List<ProductsBatch> products = response!.products!
          .where((product) =>
              product.quantitySeparate < product.quantity ||
              product.isSendOdoo == 0)
          .toList();
      filteredProducts.clear();
      filteredProducts.addAll(products);
      emit(LoadProductsBatchSuccesStateBD(
          listOfProductsBatch: filteredProducts));
    } catch (e, s) {
      debugPrint("❌ Error en el _onEditProductEvent: $e -> $s");
    }
  }

  //*evento para dejar pendiente la separacion
  void _onPickingPendingEvent(
      ProductPendingEvent event, Emitter<BatchState> emit) async {
    try {
      emit(ProductPendingLoading());
      if (filteredProducts.isEmpty) {
        return;
      }
      //cambiamos el estado del producto a pendiente
      await db.setFieldTableBatchProducts(
          batchWithProducts.batch?.id ?? 0,
          event.product.idProduct ?? 0,
          'is_pending',
          1,
          event.product.idMove ?? 0,
          event.type);

      //deseleccionamos el producto actual
      if (event.product.productIsOk == 1) {
        await db.setFieldTableBatchProducts(
            batchWithProducts.batch?.id ?? 0,
            event.product.idProduct ?? 0,
            'product_is_ok',
            0,
            event.product.idMove ?? 0,
            event.type);
      }

      //marcamos el producto con la ubicacion no leida
      await db.setFieldTableBatchProducts(
          batchWithProducts.batch?.id ?? 0,
          event.product.idProduct ?? 0,
          'is_location_is_ok',
          0,
          event.product.idMove ?? 0,
          event.type);

      //marcamos el producto como no leido
      await db.setFieldTableBatchProducts(
          batchWithProducts.batch?.id ?? 0,
          event.product.idProduct ?? 0,
          'is_quantity_is_ok',
          0,
          event.product.idMove ?? 0,
          event.type);

      //product_is_ok
      await db.setFieldTableBatchProducts(
          batchWithProducts.batch?.id ?? 0,
          event.product.idProduct ?? 0,
          'product_is_ok',
          0,
          event.product.idMove ?? 0,
          event.type);

      //ordenamos los productos por ubicacion
      await sortProductsByLocationId(event.type);
      add(FetchBatchWithProductsEvent(
          batchWithProducts.batch?.id ?? 0, event.type));
      emit(ProductPendingSuccess());
    } catch (e, s) {
      emit(ProductPendingError());
      debugPrint('❌ Error _onPickingPendingEvent: $e, $s');
    }
  }

  ///* evento para finalizar la separacion
  void _onPickingOkEvent(PickingOkEvent event, Emitter<BatchState> emit) async {
    try {
      emit(PickingOkLoading());

      //bloqueamos el cierre del batch si hay productos pendientes de envio
      //(guardados sin conexion con is_send_odoo = 0)
      final batchDB =
          await db.getBatchWithProducts(event.batchId, event.type);
      final pendientes =
          batchDB?.products?.where((p) => p.isSendOdoo == 0).length ?? 0;
      if (pendientes > 0) {
        emit(PickingOkBlockedPendingSend(pendientes));
        //intentamos sincronizar de una vez por si ya hay conexion
        add(SyncPendingProductsEvent(event.type));
        return;
      }

      await db.batchPickingRepository
          .setFieldTableBatch(event.batchId, 'is_separate', 1, event.type);

      emit(PickingOkState());
    } catch (e, s) {
      emit(PickingOkError());
      debugPrint("❌ Error en PickingOkEvent $e -> $s");
    }
  }

  //*evento para reenviar los productos guardados sin conexion (is_send_odoo = 0)
  void _onSyncPendingProductsEvent(
      SyncPendingProductsEvent event, Emitter<BatchState> emit) async {
    if (_isSyncingPending) return;
    _isSyncingPending = true;
    try {
      if (!await _networkInfo.isConnected) return;

      //todos los productos pendientes del tipo, sin importar el batch:
      //cubre pendientes de varios batches acumulados sin conexion
      final products = await db.getProducts(event.type);
      final pendientes = products.where((p) => p.isSendOdoo == 0).toList();
      if (pendientes.isEmpty) return;

      debugPrint(
          "📡 Sincronizando ${pendientes.length} producto(s) pendiente(s)");
      emit(SyncPendingProductsLoading());

      //enviamos uno por uno; cada Item lleva su propio batchId
      int enviados = 0;
      for (final product in pendientes) {
        final ok = await _sendPendingProductToOdoo(product, event.type);
        if (ok) enviados++;
        debugPrint(
            "📡 Pendiente ${product.idProduct} (batch ${product.batchId}): ${ok ? 'enviado ✅' : 'falló ❌'}");
      }

      emit(SyncPendingProductsSuccess(enviados, pendientes.length));
    } catch (e, s) {
      debugPrint("❌ Error en SyncPendingProductsEvent $e -> $s");
    } finally {
      _isSyncingPending = false;
    }
  }

  //* reenvía un producto pendiente a odoo (mismo Item que sendProuctOdoo)
  Future<bool> _sendPendingProductToOdoo(
      ProductsBatch product, String type) async {
    try {
      final double cantidadSeparada =
          (product.quantitySeparate ?? 0).toDouble();
      final double cantidadSolicitada = (product.quantity ?? 0).toDouble();
      final bool esExceso = cantidadSeparada > cantidadSolicitada;
      final bool esComponentes = type == 'components';
      final bool tienePermisoExceso =
          configurations.result?.result?.allowMoveExcessProduction == true;

      double cantidadFinal = cantidadSeparada;
      if (esExceso && !(esComponentes && tienePermisoExceso)) {
        cantidadFinal = cantidadSolicitada;
      }

      final userid = await PrefUtils.getUserId();

      //batch propio del producto (puede ser distinto al batch en memoria)
      final batchDB =
          await db.getBatchWithProducts(product.batchId ?? 0, type);

      final response = await repository.sendPicking(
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
            fechaTransaccion: fechaNaive(product.fechaTransaccion),
          ),
        ],
      );

      if (response.result?.code == 200) {
        await db.setFieldTableBatchProducts(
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
      debugPrint("❌ Error en _sendPendingProductToOdoo $e -> $s");
      return false;
    }
  }

  @override
  Future<void> close() {
    _networkSubscription?.cancel();
    return super.close();
  }

  //*metodo para cambiar la cantidad seleccionada
  void _onChangeQuantitySelectedEvent(
      ChangeQuantitySeparate event, Emitter<BatchState> emit) async {
    try {
      // >= 0 (no > 0): con "cantidad 0 + novedad" el guard anterior nunca
      // escribía quantity_separate=0 en SQLite. sendProuctOdoo relee ese
      // campo fresco de la BD local (getProductBatch) antes de enviar, así
      // que quedaba con el valor previo (la cantidad solicitada por
      // defecto) y eso era lo que llegaba a Odoo, no el 0 reportado.
      if (event.quantity >= 0) {
        quantitySelected = event.quantity;
        await db.setFieldTableBatchProducts(
            batchWithProducts.batch?.id ?? 0,
            event.productId,
            'quantity_separate',
            event.quantity,
            event.idMove,
            event.type);
      }
      emit(ChangeQuantitySeparateStateSuccess(quantitySelected));
    } catch (e, s) {
      emit(ChangeQuantitySeparateStateError('Error al separar cantidad'));
      debugPrint('❌ Error en ChangeQuantitySeparate: $e -> $s ');
    }
  }

  //*evento para aumentar la cantidad
  void _onAddQuantitySeparateEvent(
      AddQuantitySeparate event, Emitter<BatchState> emit) async {
    try {
      if (quantitySelected > (currentProduct.quantity ?? 0)) {
        return;
      } else {
        quantitySelected = quantitySelected + event.quantity;
        await db.incremenQtytProductSeparate(batchWithProducts.batch?.id ?? 0,
            event.productId, event.idMove, event.quantity, event.type);
        emit(ChangeQuantitySeparateStateSuccess(quantitySelected));
      }
    } catch (e, s) {
      emit(ChangeQuantitySeparateStateError('Error al aumentar cantidad'));
      debugPrint("❌ Error en el AddQuantitySeparate $e ->$s");
    }
  }

//* metodo para cargar las variables de la vista dependiendo del estado de los productos y del batch
  void _onLoadDataInfoEvent(
      LoadDataInfoEvent event, Emitter<BatchState> emit) async {
    try {
      emit(LoadDataInfoLoading());

      // 🔍 Filtrar productos con isSeparate == 0

      final separatedProducts =
          filteredProducts.where((p) => p.isSeparate == 0).toList();

      // 🧠 Selección del producto actual
      //todo revisar este caso de que sea = 1
      if (separatedProducts.length != 0) {
        currentProduct = separatedProducts.first;
        // ✅ Cargar estados de validación
        if (currentProduct.locationId == oldLocation) {
          locationIsOk = true;
        } else {
          locationIsOk = currentProduct.isLocationIsOk == 1;
        }

        productIsOk = currentProduct.productIsOk == 1;
        locationDestIsOk = currentProduct.locationDestIsOk == 1;
        quantityIsOk = currentProduct.isQuantityIsOk == 1;
        index = batchWithProducts.batch?.indexList ?? 0;
        quantitySelected = currentProduct.quantitySeparate ?? 0;
        _isProcessing = false;
      }

      debugPrint('currentProduct: ${currentProduct.toMap()}');

      emit(LoadDataInfoSuccess());
    } catch (e, s) {
      emit(LoadDataInfoError("Error al cargar las variables de estado"));
      debugPrint("❌ Error en LoadDataInfoEvent $e -> $s");
    }
  }

//* Metodo para enviar al wms
  Future<(bool, String)> sendProuctOdoo(String type) async {
    try {
      debugPrint("sendProuctOdoo ------------");
      DateTime dateTimeActuality = DateTime.now();

      // Traemos el producto actualizado de la BD local
      final product = await db.getProductBatch(batchWithProducts.batch?.id ?? 0,
          currentProduct.idProduct ?? 0, currentProduct.idMove ?? 0, type);

      // --- CÁLCULO DE TIEMPO (Simplificado) ---
      double secondsDifference = 0.0;
      try {
        // Nota: Asegúrate de que esta lógica de tiempo sea la que necesitas.
        // Actualmente comparas 'now' con 'now', lo que suele dar 0.
        // Si tienes una fecha de inicio guardada, úsala aquí en lugar de dateTimeActuality.
        Duration difference = dateTimeActuality.difference(DateTime.now());
        secondsDifference = difference.inMilliseconds / 1000.0;
      } catch (e) {
        debugPrint("❌ Error al calcular tiempo: $e");
      }

      // --- CÁLCULO DE CANTIDAD A ENVIAR ---
      // 1. Extraemos valores para legibilidad
      final double cantidadSeparada =
          (product?.quantitySeparate ?? 0).toDouble();
      final double cantidadSolicitada = (product?.quantity ?? 0).toDouble();

      // 2. Variables de control
      final bool esExceso = cantidadSeparada > cantidadSolicitada;
      final bool esComponentes = type == 'components';
      // Asumimos que la variable 'configurations' es accesible en este Bloc
      final bool tienePermisoExceso =
          configurations.result?.result?.allowMoveExcessProduction == true;

      // 3. Determinamos la cantidad final
      double cantidadFinal = cantidadSeparada;

      if (esExceso) {
        if (esComponentes && tienePermisoExceso) {
          // ✅ PERMITIDO: Es componentes y tiene permiso -> Enviamos el exceso
          cantidadFinal = cantidadSeparada;
        } else {
          // 🚫 BLOQUEADO: Es batch o no tiene permiso -> Recortamos a lo solicitado
          cantidadFinal = cantidadSolicitada;
        }
      }
      // Si no es exceso, 'cantidadFinal' ya es igual a 'cantidadSeparada'

      // --- VALIDACIÓN DE CONEXIÓN (modo offline) ---
      // Sin conexión: el proceso local ya quedó completo (is_separate = 1,
      // quantity_separate intacta). Marcamos is_send_odoo = 0 para que el
      // producto quede pendiente y se reenvíe al recuperar la conexión.
      if (!await _networkInfo.isConnected) {
        await db.setFieldTableBatchProducts(
          product?.batchId ?? 0,
          product?.idProduct ?? 0,
          'is_send_odoo',
          0,
          product?.idMove ?? 0,
          type,
        );
        return (true, '');
      }

      final userid = await PrefUtils.getUserId();

      // --- ENVIAMOS A ODOO ---
      final response = await repository.sendPicking(
          tipoPicking: type,
          idBatch: product?.batchId ?? 0,
          timeTotal: secondsDifference,
          cantItemsSeparados: batchWithProducts.batch?.productSeparateQty ?? 0,
          listItem: [
            Item(
              idMove: product?.idMove ?? 0,
              productId: product?.idProduct ?? 0,
              lote: product?.lotId ?? '',
              // ✅ USAMOS LA VARIABLE YA CALCULADA
              cantidad: cantidadFinal,
              novedad: product?.observation == ""
                  ? 'Sin novedad'
                  : product?.observation ?? '',
              timeLine: product?.timeSeparate == null
                  ? 30.0
                  : product?.timeSeparate.toDouble(),
              muelle: product?.muelleId ?? 0,
              idOperario: userid,

              fechaTransaccion: fechaNaive(product?.fechaTransaccion),
            ),
          ]);

      // --- MANEJO DE RESPUESTA ---
      if (response.result?.code == 200) {
        for (var resultProduct in response.result!.result!) {
          await db.setFieldTableBatchProducts(
            resultProduct.idBatch ?? 0,
            resultProduct.idProduct ?? 0,
            'is_send_odoo',
            1,
            resultProduct.idMove ?? 0,
            type,
          );
        }
        return (true, '');
      } else {
        //marcamos el producto como no enviado a odoo
        await db.setFieldTableBatchProducts(
          product?.batchId ?? 0,
          product?.idProduct ?? 0,
          'is_send_odoo',
          null,
          product?.idMove ?? 0,
          type,
        );
//marcamos el producto como no separado
        await db.setFieldTableBatchProducts(
          product?.batchId ?? 0,
          product?.idProduct ?? 0,
          'is_separate',
          0,
          currentProduct.idMove ?? 0,
          type,
        );

        //marcamos el producto como no leido
        await db.setFieldTableBatchProducts(
          product?.batchId ?? 0,
          product?.idProduct ?? 0,
          'is_selected',
          0,
          currentProduct.idMove ?? 0,
          type,
        );

        //volvemos a dejar la cantidad en 0
        await db.setFieldTableBatchProducts(
          product?.batchId ?? 0,
          product?.idProduct ?? 0,
          'quantity_separate',
          0,
          currentProduct.idMove ?? 0,
          type,
        );
        return (false, response.result?.msg ?? 'Error al enviar a Odoo');
      }
    } catch (e, s) {
      debugPrint("❌ Error en sendProuctOdoo: $e -> $s");
      return (false, 'Exception en sendProuctOdoo');
    }
  }

  Future<(bool, String)> sendProuctEditOdoo(
      ProductsBatch productEdit, dynamic cantidad, String type) async {
    debugPrint("sendProuctEditOdoo ------------");
    DateTime dateTimeActuality = DateTime.parse(DateTime.now().toString());
    //traemos un producto de la base de datos  ya anteriormente guardado
    final product = await db.getProductBatch(productEdit.batchId ?? 0,
        productEdit.idProduct ?? 0, productEdit.idMove ?? 0, type);

    //todo: tiempor por batch
    //tiempo de separacion del producto, lo traemos de la bd
    final starTime = await db.batchPickingRepository
        .getFieldTableBatch(productEdit.batchId ?? 0, 'start_time_pick', type);
    DateTime dateTimeStart = starTime == "null" || starTime.isEmpty
        ? DateTime.now()
        : DateTime.parse(starTime);
    // Calcular la diferencia
    Duration difference = dateTimeActuality.difference(dateTimeStart);
    // Obtener la diferencia en segundos
    double secondsDifference = difference.inMilliseconds / 1000.0;
    final userid = await PrefUtils.getUserId();

    //asignamos timepo total si esta en null
    if (product?.timeSeparate == null) {
      await db.setFieldTableBatchProducts(
          productEdit.batchId ?? 0,
          productEdit.idProduct ?? 0,
          'time_separate',
          30,
          productEdit.idMove ?? 0,
          type);
    }

    DateTime fechaTransaccion = DateTime.now();

    //enviamos el producto a odoo
    final response = await repository.sendPicking(
        tipoPicking: type,
        idBatch: product?.batchId ?? 0,
        timeTotal: secondsDifference,
        cantItemsSeparados: batchWithProducts.batch?.productSeparateQty ?? 0,
        listItem: [
          Item(
              idMove: product?.idMove ?? 0,
              productId: product?.idProduct ?? 0,
              lote: product?.lotId ?? '',
              cantidad: cantidad,
              novedad: (cantidad == product?.quantity)
                  ? 'Sin novedad'
                  : product?.observation ?? 'Sin novedad',
              timeLine: product?.timeSeparate == null
                  ? 30.0
                  : product?.timeSeparate.toDouble(),
              muelle: product?.muelleId ?? 0,
              idOperario: userid,
              fechaTransaccion: fechaNaive(product?.fechaTransaccion,
                  fallback: fechaTransaccion)),
        ]);

    if (response.result?.code == 200) {
      //recorremos todos los resultados de la respuesta
      for (var resultProduct in response.result!.result!) {
        await db.setFieldTableBatchProducts(
          resultProduct.idBatch ?? 0,
          resultProduct.idProduct ?? 0,
          'is_send_odoo',
          1,
          resultProduct.idMove ?? 0,
          type,
        );

        //marcamos el producto como no separado
        await db.setFieldTableBatchProducts(
          resultProduct.idBatch ?? 0,
          resultProduct.idProduct ?? 0,
          'is_separate',
          1,
          resultProduct.idMove ?? 0,
          type,
        );
      }

      return (true, 'Success');
    } else {
      //marcamos el producto como no enviado a odoo
      await db.setFieldTableBatchProducts(
        product?.batchId ?? 0,
        product?.idProduct ?? 0,
        'is_send_odoo',
        null,
        product?.idMove ?? 0,
        type,
      );

      // //volvemos a dejar la cantidad en 0
      // await db.setFieldTableBatchProducts(
      //   product?.batchId ?? 0,
      //   product?.idProduct ?? 0,
      //   'quantity_separate',
      //   product.quantitySeparate ?? 0,
      //   currentProduct.idMove ?? 0,
      //   type,
      // );

      debugPrint(
          "cantidad del producto separada : ${product?.quantitySeparate}");
      debugPrint("cantidad del producto  : ${product?.quantity}");

      return (false, response.result?.msg ?? 'Error al enviar a wms');
    }
  }

  void _onValidateFields(ValidateFieldsEvent event, Emitter<BatchState> emit) {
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

  void _onSelectNovedadEvent(
      SelectNovedadEvent event, Emitter<BatchState> emit) {
    try {
      selectedNovedad = event.novedad;
      emit(SelectNovedadStateSuccess(event.novedad));
    } catch (e, s) {
      emit(SelectNovedadStateError('Errror al seleccionar novedad'));
      debugPrint('❌ Error en el SelectNovedadEvent $e ->$s');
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

  void getMuelles() {
    try {
      muelles.clear();
      if (batchWithProducts.batch?.muelle?.isNotEmpty == true) {
        muelles.add(batchWithProducts.batch?.muelle ?? '');
      }
    } catch (e, s) {
      debugPrint("❌ Error en el getMuelles $e ->$s");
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

  void _onChangeCurrentProduct(
      ChangeCurrentProduct event, Emitter<BatchState> emit) async {
    try {
      viewQuantity = false;
      emit(CurrentProductChangedStateLoading());

      // Desseleccionamos el producto ya separado
      await db.setFieldTableBatchProducts(
          batchWithProducts.batch?.id ?? 0,
          event.currentProduct.idProduct ?? 0,
          'is_selected',
          0,
          currentProduct.idMove ?? 0,
          event.type);

      DateTime dateTimeActuality = DateTime.parse(DateTime.now().toString());

      // Actualizamos el tiempo total del producto ya separado
      await db.endStopwatchProduct(
          batchWithProducts.batch?.id ?? 0,
          dateTimeActuality.toString(),
          currentProduct.idProduct ?? 0,
          currentProduct.idMove ?? 0,
          event.type);

      final starTimeProduct = await db.getFieldTableProducts(
          currentProduct.batchId ?? 0,
          currentProduct.idProduct ?? 0,
          currentProduct.idMove ?? 0,
          "time_separate_start",
          event.type);

      DateTime dateTimeStartProduct =
          starTimeProduct == "null" || starTimeProduct.isEmpty
              ? DateTime.parse(DateTime.now().toString())
              : DateTime.parse(starTimeProduct);

      // Calcular la diferencia del producto ya separado
      Duration differenceProduct =
          dateTimeActuality.difference(dateTimeStartProduct);

      // Obtener la diferencia en segundos
      double secondsDifferenceProduct =
          differenceProduct.inMilliseconds / 1000.0;

      await db.totalStopwatchProduct(
          batchWithProducts.batch?.id ?? 0,
          currentProduct.idProduct ?? 0,
          currentProduct.idMove ?? 0,
          secondsDifferenceProduct,
          event.type);

      final (success, errorMessage) = await sendProuctOdoo(event.type);

      if (!success) {
        emit(CurrentProductChangedStateError(errorMessage));
        return;
      }

      if (filteredProducts.where((product) => product.isSeparate == 0).length !=
          0) {
        productIsOk = false;
        quantityIsOk = false;
        currentProduct = filteredProducts
            .where((product) => product.isSeparate == 0)
            .toList()
            .first;
        if (currentProduct.locationId == oldLocation) {
          debugPrint('La ubicación es igual');
          locationIsOk = true;
        } else {
          locationIsOk = false;
          debugPrint('La ubicación es diferente');
        }

        await db.startStopwatch(
          batchWithProducts.batch?.id ?? 0,
          currentProduct.idProduct ?? 0,
          currentProduct.idMove ?? 0,
          DateTime.now().toString(),
          event.type,
        );
      }
      emit(CurrentProductChangedState(
          currentProduct: currentProduct, index: index));

      add(FetchBatchWithProductsEvent(
          batchWithProducts.batch?.id ?? 0, event.type));

      //mostramos todas las variables

      return;
      // }
    } catch (e, s) {
      emit(CurrentProductChangedStateError('Error al cambiar de producto'));
      debugPrint("❌ Error en el ChangeCurrentProduct $e ->$s");
    }
  }

  void _onChangeQuantityIsOkEvent(
      ChangeIsOkQuantity event, Emitter<BatchState> emit) async {
    try {
      if (event.isOk) {
        await db.setFieldTableBatchProducts(event.batchId, event.productId,
            'is_quantity_is_ok', 1, event.idMove, event.type);
      }
      quantityIsOk = event.isOk;
      emit(ChangeQuantityIsOkState(
        quantityIsOk,
      ));
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeIsOkQuantity $e ->$s");
    }
  }

  void _onChangeLocationIsOkEvent(
      ChangeLocationIsOkEvent event, Emitter<BatchState> emit) async {
    try {
      if (isLocationOk) {
        await db.setFieldTableBatchProducts(
          event.batchId,
          event.productId,
          'is_location_is_ok',
          1,
          event.idMove,
          event.type,
        );

        //cuando se lea la ubicacion se selecciona el batch
        await db.batchPickingRepository
            .setFieldTableBatch(event.batchId, 'is_selected', 1, event.type);
        locationIsOk = true;
        emit(ChangeLocationIsOkState(
          locationIsOk,
        ));
      }
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeLocationIsOkEvent $e ->$s");
    }
  }

  void _onChangeLocationDestIsOkEvent(
      ChangeLocationDestIsOkEvent event, Emitter<BatchState> emit) async {
    try {
      if (event.locationDestIsOk) {
        await db.setFieldTableBatchProducts(event.batchId, event.productId,
            'location_dest_is_ok', 1, event.idMove, event.type);
      }
      locationDestIsOk = event.locationDestIsOk;
      emit(ChangeLocationDestIsOkState(
        locationDestIsOk,
      ));
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeLocationDestIsOkEvent $e ->$s");
    }
  }

  void _onChangeProductIsOkEvent(
      ChangeProductIsOkEvent event, Emitter<BatchState> emit) async {
    try {
      if (event.productIsOk) {
        //empezamos el tiempo de separacion del batch y del producto
        await db.startStopwatch(
          event.batchId,
          event.productId,
          event.idMove,
          DateTime.now().toString(),
          event.type,
        );

        //calculamos la fecha de transaccion
        DateTime fechaTransaccion = DateTime.now();
        String fechaFormateada = formatoFecha(fechaTransaccion);
        //agregamos la fecha de transaccion
        await db.dateTransaccionProduct(
          event.batchId,
          fechaFormateada,
          event.productId,
          event.idMove,
          event.type,
        );

        await db.setFieldTableBatchProducts(event.batchId, event.productId,
            'is_quantity_is_ok', 1, event.idMove, event.type);
        quantityIsOk = event.productIsOk;

        await db.setFieldTableBatchProducts(event.batchId, event.productId,
            'is_selected', 1, event.idMove, event.type);
        await db.setFieldTableBatchProducts(event.batchId, event.productId,
            'product_is_ok', 1, event.idMove, event.type);
      }
      productIsOk = event.productIsOk;
      emit(ChangeProductIsOkState(
        productIsOk,
      ));
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeProductIsOkEvent $e ->$s");
    }
  }

  void _onClearSearchEvent(
      ClearSearchProudctsBatchEvent event, Emitter<BatchState> emit) async {
    try {
      searchController.clear();
      filteredProducts.clear();
      filteredProducts.addAll(batchWithProducts.products!);
      await sortProductsByLocationId(event.type);
      emit(LoadProductsBatchSuccesState(listOfProductsBatch: filteredProducts));
    } catch (e, s) {
      debugPrint("❌ Error en el ClearSearchProudctsBatchEvent $e ->$s");
    }
  }

  void _onSearchBacthEvent(
      SearchProductsBatchEvent event, Emitter<BatchState> emit) async {
    final query = event.query.toLowerCase();
    if (query.isEmpty) {
      filteredProducts.clear();
      filteredProducts = batchWithProducts
          .products!; // Si la búsqueda está vacía, mostrar todos los productos
      await sortProductsByLocationId(event.type);
    } else {
      filteredProducts = batchWithProducts.products!.where((batch) {
        return batch.productId?.toLowerCase().contains(query) ??
            false || batch.barcode?.toLowerCase().contains(query) ??
            false || batch.origin?.toLowerCase().contains(query) ??
            false || batch.productCode?.toLowerCase().contains(query) ??
            false ||
                batch.locationId.contains(query) ||
                false; // Buscar en lotes también
      }).toList();
    }
    emit(LoadProductsBatchSuccesState(
        listOfProductsBatch: filteredProducts)); // Emitir la lista filtrada
  }

  void _onFetchBatchWithProductsEvent(
      FetchBatchWithProductsEvent event, Emitter<BatchState> emit) async {
    try {
      batchWithProducts = BatchWithProducts();
      typePicking = event.type;

      final response = await DataBaseSqlite()
          .getBatchWithProducts(event.batchId, event.type);

      if (response != null) {
        batchWithProducts = response;

        if (batchWithProducts.products!.isEmpty) {
          debugPrint('No hay productos en el batch');
          emit(EmptyroductsBatch());
          return;
        }

        filteredProducts.clear();
        filteredProducts.addAll(batchWithProducts.products!);

        await sortProductsByLocationId(event.type);

        add(LoadDataInfoEvent());
        getPosicions();
        products();

        add(FetchBarcodesProductEvent());

        emit(LoadProductsBatchSuccesStateBD(
            listOfProductsBatch: filteredProducts));
      } else {
        batchWithProducts = BatchWithProducts();
        debugPrint('No se encontró el batch con ID: ${event.batchId}');
      }
    } catch (e, s) {
      debugPrint("❌ Error en el FetchBatchWithProductsEvent $e ->$s");
    }
  }

//*metodo para ordenar los productos por ubicacion
  Future<List<ProductsBatch>> sortProductsByLocationId(String type) async {
    try {
      final products = filteredProducts.toList();
      final batch = batchWithProducts.batch;

      //traemos el batch actualizado
      final batchUpdated =
          await db.batchPickingRepository.getBatchById(batch?.id ?? 0, type);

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
      List<ProductsBatch> pendingProducts =
          products.where((product) => product.isPending == 1).toList();

      // Filtrar los productos que no están pendientes
      List<ProductsBatch> nonPendingProducts =
          products.where((product) => product.isPending != 1).toList();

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

  /// 📊 PORCENTAJE REAL (Para mostrar en UI visualmente)
  /// Calcula el porcentaje ignorando los excesos.
  /// Ej: Pides 10, Llevas 100 -> Para la suma solo cuenta 10.
  String calcularProgresoReal() {
    try {
      if (batchWithProducts.products == null ||
          batchWithProducts.products!.isEmpty) {
        return "0.00";
      }

      double sumaRequeridaTotal = 0;
      double sumaAvanzadaReal = 0; // Esta suma tiene "tope" por producto

      for (var product in batchWithProducts.products!) {
        double solicitado = (product.quantity ?? 0).toDouble();
        double separado = (product.quantitySeparate ?? 0).toDouble();

        sumaRequeridaTotal += solicitado;

        // LOGICA CLAVE:
        // Si separaste más de lo pedido (Exceso), para el % global solo sumamos lo pedido.
        // Si separaste menos, sumamos lo que llevas.
        if (separado > solicitado) {
          sumaAvanzadaReal += solicitado; // Topeamos al 100% de este item
        } else {
          sumaAvanzadaReal += separado;
        }
      }

      if (sumaRequeridaTotal == 0) return "0.00";

      final progress = (sumaAvanzadaReal / sumaRequeridaTotal) * 100;

      // Con esta lógica, el progreso nunca será > 100% si hay faltantes.
      // Solo será 100% si todo está completo (incluso si hay excesos).
      return progress.toStringAsFixed(2);
    } catch (e) {
      debugPrint("Error calculando progreso real: $e");
      return "0.00";
    }
  }

  /// ✅ VALIDACIÓN ESTRICTA (Para el if de validatePicking)
  /// Retorna TRUE solo si absolutamente todos los productos
  /// tienen una cantidad separada mayor o igual a la solicitada.
  bool isPickingCompleto() {
    if (batchWithProducts.products == null ||
        batchWithProducts.products!.isEmpty) {
      return false;
    }

    // Iteramos producto por producto
    for (var product in batchWithProducts.products!) {
      double solicitado = (product.quantity ?? 0).toDouble();
      double separado = (product.quantitySeparate ?? 0).toDouble();

      // Si ALGUNO tiene menos de lo solicitado, el picking NO está completo
      // Nota: Aquí el exceso en otro producto no importa, este if falla inmediatamente.
      if (separado < solicitado) {
        return false;
      }
    }

    // Si pasó por todos y ninguno falló, entonces está completo.
    return true;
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
      String formattedTime = '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';

      return formattedTime;
    } catch (e, s) {
      debugPrint("❌ Error en el formatSecondsToHHMMSS $e ->$s");
      return "";
    }
  }
}
