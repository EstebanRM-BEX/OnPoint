// ignore_for_file: unrelated_type_equality_checks

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/features/user/data/models/user_configuration_model.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/core/services/configuracion_cache_service.dart';
import 'package:wms_app/src/presentation/models/response_ubicaciones_model.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_product/product_inventario_repository.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_ubicaciones/paginador_ubicaciones.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_ubicaciones/ubicaciones_repository.dart';
import 'package:wms_app/src/presentation/views/conteo/data/conteo_repository.dart';
import 'package:wms_app/src/presentation/views/conteo/models/conteo_response_model.dart';
import 'package:wms_app/src/presentation/views/conteo/models/request_send_product_model.dart';
import 'package:wms_app/src/presentation/views/conteo/models/response_send_product_model.dart';
import 'package:wms_app/features/inventario/domain/entities/lote_producto_inventario.dart';
import 'package:wms_app/features/inventario/domain/usecases/crear_lote_inventario.dart';
import 'package:wms_app/features/inventario/domain/usecases/get_lotes_producto.dart';
import 'package:wms_app/features/inventario/domain/usecases/get_url_imagen_producto.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/src/presentation/providers/db/models/response_products_model.dart';
import 'package:wms_app/src/presentation/views/recepcion/models/response_lotes_product_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';
import 'package:collection/collection.dart'; // Importa esta librería
import 'package:wms_app/core/bloc/safe_bloc_mixin.dart';

part 'conteo_event.dart';
part 'conteo_state.dart';

class ConteoBloc extends Bloc<ConteoEvent, ConteoState> with SafeBlocMixin<ConteoEvent, ConteoState> {
  final ConteoRepository _repository = ConteoRepository();
  //*base de datos
  DataBaseSqlite db = DataBaseSqlite();

  DatumConteo ordenConteo = DatumConteo();
  List<DatumConteo> ordenesDeConteo = [];
  List<DatumConteo> ordenesDeConteoOriginals = [];
  List<CountedLine> lineasContadas = [];
  List<Allowed> productosOrdenConteo = [];
  List<Allowed> ubicacionesConteo = [];
  List<Allowed> categoriasConteo = [];
  List<Barcodes> listOfBarcodes = [];
  List<Barcodes> listAllOfBarcodes = [];
  //lista de lotes de un producto
  List<LotesProduct> listLotesProduct = [];
  List<LotesProduct> listLotesProductFilters = [];
  //*lista de todas las pocisiones de los productos del batchs
  List<String> positionsOrigen = [];

  //configuracion del usuario //permisos
  UserConfigurationModel configurations = UserConfigurationModel();

  TextEditingController newLoteController = TextEditingController();
  TextEditingController searchControllerLote = TextEditingController();
  TextEditingController dateLoteController = TextEditingController();
  TextEditingController searchControllerLocation = TextEditingController();
  TextEditingController searchControllerProducts = TextEditingController();

  //*valores de scanvalueS

  String scannedValue1 = '';
  String scannedValue2 = '';
  String scannedValue3 = '';
  String scannedValue4 = '';
  String scannedValue5 = '';
  String scannedValue6 = '';

  String oldLocation = '';
  String dateInicio = '';
  String dateFin = "";

  // //*validaciones de campos del estado de la vista
  bool loteIsOk = false;
  bool isLocationOk = true;
  bool isProductOk = true;
  bool isLocationDestOk = true;
  bool isQuantityOk = true;
  bool isLoteOk = true;

  bool viewQuantity = false;

  //*variables para validar
  bool locationIsOk = false;
  bool productIsOk = false;
  bool locationDestIsOk = false;
  bool quantityIsOk = false;

  String ubicacionExpanded = '';

  dynamic quantitySelected = 0;

  List<String> listOfProductsName = [];

  LotesProduct? currentProductLote;
  //*ubicaciones de "nuevo producto". Según el filterType de la orden salen
  //de dos fuentes:
  //- location / combined: las ubicaciones de la orden (pocas, en memoria).
  //- category / product / general: la maestra (hasta ~19 mil por cliente),
  //  consultada en SQLite por página. Ver docs/plan_ubicaciones_sqlite.md.
  late final PaginadorUbicaciones paginadorUbicaciones =
      PaginadorUbicaciones(() => db.ubicacionesRepository);
  List<ResultUbicaciones> _ubicacionesOrden = [];
  List<ResultUbicaciones> _ubicacionesOrdenBusqueda = [];
  int _versionOrden = 0;

  /// La maestra de ubicaciones tiene datos (lo confirma
  /// [GetLocationsConteoEvent]).
  bool maestraUbicacionesLista = false;

  /// La orden restringe las ubicaciones a las suyas.
  bool get _ubicacionesDeOrden =>
      ordenConteo.filterType == 'combined' ||
      ordenConteo.filterType == 'location';

  /// Ubicaciones válidas de la orden en memoria (solo location/combined).
  List<ResultUbicaciones> get ubicacionesFilters =>
      _ubicacionesDeOrden ? _ubicacionesOrden : paginadorUbicaciones.items;

  /// Resultado de la búsqueda vigente (lo que muestra la lista).
  List<ResultUbicaciones> get ubicacionesFiltersSearch => _ubicacionesDeOrden
      ? _ubicacionesOrdenBusqueda
      : paginadorUbicaciones.items;
  bool get hayMasUbicaciones =>
      !_ubicacionesDeOrden && paginadorUbicaciones.hayMas;
  int get versionUbicaciones => paginadorUbicaciones.version + _versionOrden;

  /// Restricción de la maestra según el filterType (category/product: todas;
  /// general: las del almacén de la orden; otro valor: ninguna).
  FiltroUbicaciones get _filtroMaestra {
    switch (ordenConteo.filterType) {
      case 'category':
      case 'product':
        return FiltroUbicaciones.todas;
      case 'general':
        final warehouseId = ordenConteo.warehouseId ?? 0;
        return warehouseId == 0
            ? FiltroUbicaciones.todas
            : FiltroUbicaciones(warehouseId: warehouseId);
      default:
        return const FiltroUbicaciones(ids: {});
    }
  }

  void _resetUbicaciones() {
    _ubicacionesOrden = [];
    _ubicacionesOrdenBusqueda = [];
    _versionOrden++;
    paginadorUbicaciones.reset();
  }

  //productos de "nuevo producto": páginas de una consulta a SQLite. El
  //catálogo completo (~72 mil filas) ya no se carga en memoria: con él la
  //app moría por OutOfMemoryError en PDAs (ver
  //docs/plan_fix_oom_catalogo_productos.md).
  List<Product> productosFiltersSearch = [];
  bool hayMasProductos = false;
  static const _paginaProductos = 50;
  String _queryProductos = '';
  // Sube con cada búsqueda nueva: una página que llega tarde no se mezcla
  // con los resultados de otra búsqueda.
  int _busquedaProductos = 0;

  //producto actual
  Product? currentNewProduct;
  ResultUbicaciones? currentUbication;


  //*producto en posicion actual
  CountedLine currentProduct = CountedLine();

  ConteoBloc() : super(ConteoInitial()) {
    //evento para obtener la lista de conteos
    on<GetConteosEvent>(_onGetConteosEvent);
    //evento para obtener la lista de conteos desde la bd
    on<GetConteosFromDBEvent>(_onGetConteosFromDBEvent);
    //evento para cargar un conteo especifico
    on<LoadConteoAndProductsEvent>(_onLoadConteoEvent);

    on<ValidateFieldsEvent>(_onValidateFields);

    //metodo para cargar el producto actual
    on<LoadCurrentProductEvent>(_onLoadCurrentProductEvent);

    on<LoadConfigurationsUserConteo>(_onLoadConfigurationsUserEvent);

    //*cambiar el estado de las variables
    on<ChangeLocationIsOkEvent>(_onChangeLocationIsOkEvent);

    //*cantidad
    on<ChangeIsOkQuantity>(_onChangeQuantityIsOkEvent);
    //*evento para cambiar la cantidad seleccionada
    on<ChangeQuantitySeparate>(_onChangeQuantitySelectedEvent);

    //*cambiar el estado de las variables
    on<ChangeProductIsOkEvent>(_onChangeProductIsOkEvent);

    //metodo para expandeir ubicacion
    on<ExpandLocationEvent>(_onExpandLocationEvent);

    //*evento para reiniciar los valores
    on<ResetValuesEvent>(_onResetValuesEvent);

    //*evento para ver la cantidad
    on<ShowQuantityEvent>(_onShowQuantityEvent);

    on<AddQuantitySeparate>(_onAddQuantitySeparateEvent);

    //*evento para obtener los barcodes de un producto por paquete
    on<FetchBarcodesProductEvent>(_onFetchBarcodesProductEvent);

    //*metodo para obtener todos los lotes de un producto
    on<GetLotesProduct>(_onGetLotesProduct);
    on<SelectecLoteEvent>(_onChangeLoteIsOkEvent);

    //*metodo para crear un lote a un producto
    on<CreateLoteProduct>(_onCreateLoteProduct);
    on<SearchLotevent>(_onSearchLoteEvent, transformer: droppable());

    //metodo para enviar un producto contado al wms
    on<SendProductConteoEvent>(_onSendProductConteoEvent);
    //metodo para borrar un producto ya enviado
    on<DeleteProductConteoEvent>(_onDeleteProductConteoEvent);

    //*metodo para cargar las ubicaciones
    on<GetLocationsConteoEvent>(_onLoadLocations, transformer: restartable());

    //metodo para actualizar informacion de un producto enviado
    on<UpdateProductConteoEvent>(_onUpdateProductConteoEvent);

    //metodo para ordenar la lista de ordenes de conteo por estado
    on<OrderConteosByStateEvent>(_onOrderConteosByStateEvent);

    //todo estados para un new product
    //Metodo para cargar informacion pa crear un nuevo producto
    on<LoadNewProductEvent>(_onLoadNewProductEvent, transformer: restartable());
    //metodo para buscar una ubicacion
    // restartable: una búsqueda nueva descarta la anterior (la pantalla ya
    // espera 300 ms tras la última tecla).
    on<SearchLocationEvent>(
      _onSearchLocationEvent,
      transformer: restartable(),
    );
    on<LoadMoreUbicacionesConteoEvent>(
      _onLoadMoreUbicaciones,
      transformer: droppable(),
    );
    //*metodo para bucar un producto
    // restartable: cada tecla cancela la búsqueda anterior (debounce en el
    // handler).
    on<SearchProductEvent>(_onSearchProductEvent, transformer: restartable());
    on<LoadMoreProductsConteoEvent>(
      _onLoadMoreProductsEvent,
      transformer: droppable(),
    );
    on<ViewProductImageEvent>(_onViewProductImageEvent);
  }

  void _onViewProductImageEvent(
    ViewProductImageEvent event,
    Emitter<ConteoState> emit,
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

  void _onOrderConteosByStateEvent(
    OrderConteosByStateEvent event,
    Emitter<ConteoState> emit,
  ) {
    try {
      //segun el estado que llegue en el evento ordenamos la lista
      ordenesDeConteo = ordenesDeConteoOriginals;
      if (event.stateOrder == 'all') {
        //todas las ordenes
        ordenesDeConteo = ordenesDeConteoOriginals;
      } else if (event.stateOrder == 'done') {
        //finalizadas

        ordenesDeConteo = ordenesDeConteo
            .where((orden) => orden.numeroLineas == orden.numeroItemsContados)
            .toList();
      } else if (event.stateOrder == 'in_progress') {
        //en progreso

        ordenesDeConteo = ordenesDeConteo
            .where(
              (orden) =>
                  orden.numeroItemsContados != 0 &&
                  orden.numeroItemsContados! < orden.numeroLineas!,
            )
            .toList();
      } else if (event.stateOrder == 'pending') {
        //pendientes
        ordenesDeConteo = ordenesDeConteo
            .where((orden) => orden.numeroItemsContados == 0)
            .toList();
      }
      emit(OrderConteosByStateSuccess(ordenesDeConteo));
    } catch (e, s) {
      debugPrint("❌ Error en _onOrderConteosByStateEvent: $e, $s");
    }
  }

  //metodo para actualizar un producto enviado
  void _onUpdateProductConteoEvent(
    UpdateProductConteoEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      emit(UpdateProductLoadingEvent());
      int userId = await PrefUtils.getUserId();

      if (event.isOverwrite) {
        //actualizamos la cantidad del producto en la bd
        await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
          event.productExist.orderId ?? 0,
          event.productExist.productId ?? 0,
          'quantity_counted',
          event.quantity ?? 0,
          event.productExist.idMove.toString(),
          event.productExist.locationId.toString(),
        );

        //enviamos ese producto nuevamente al wms con la cantidad sobrescrita
        final productSend = ConteoItem(
          lineId: event.productExist.idMove.toString(),
          orderId: event.productExist.orderId ?? 0,
          productId: event.productExist.productId ?? 0,
          quantityCounted: event.quantity,
          observation: 'Sin novedad',
          timeLine: double.parse(event.productExist.time.toString()).toInt(),
          fechaTransaccion: DateFormat(
            'yyyy-MM-dd HH:mm:ss',
          ).format(DateTime.now()),
          idOperario: userId,
          locationId: event.productExist.locationId,
          loteId: event.productExist.lotId,
        );

        debugPrint("productSend: ${productSend.toJson()}");

        final response = await _repository.sendProductConteo(true, productSend);

        //validamos la respuesta
        if (response.result?.code != 200) {
          emit(
            SendProductConteoFailure(
              response.result?.msg ?? 'Error al enviar el producto',
            ),
          );
          return;
        }

        // actualizamos el estado del producto en la bd
        await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
          event.productExist.orderId ?? 0,
          event.productExist.productId ?? 0,
          'is_done_item',
          1,
          event.productExist.idMove.toString(),
          event.productExist.locationId.toString(),
        );

        emit(SendProductConteoSuccess(response));
      } else {
        //pasamos a sumar las cantidades para ese producto que ya fue enviado
        final newQuantity =
            (event.productExist.quantityCounted ?? 0) + (event.quantity ?? 0);

        debugPrint("nueva cantidad: $newQuantity");

        //actualizamos la cantidad del producto en la bd
        await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
          event.productExist.orderId ?? 0,
          event.productExist.productId ?? 0,
          'quantity_counted',
          newQuantity,
          event.productExist.idMove.toString(),
          event.productExist.locationId.toString(),
        );

        //enviamos ese producto nuevamente al wms con la cantidad sobrescrita
        final productSend = ConteoItem(
          lineId: event.productExist.idMove.toString(),
          orderId: event.productExist.orderId ?? 0,
          productId: event.productExist.productId ?? 0,
          quantityCounted: newQuantity,
          observation: 'Sin novedad',
          timeLine: double.parse(event.productExist.time.toString()).toInt(),
          fechaTransaccion: DateFormat(
            'yyyy-MM-dd HH:mm:ss',
          ).format(DateTime.now()),
          idOperario: userId,
          locationId: event.productExist.locationId,
          loteId: event.productExist.lotId,
        );
        debugPrint("productSend: ${productSend.toJson()}");
        final response = await _repository.sendProductConteo(true, productSend);
        //validamos la respuesta
        if (response.result?.code != 200) {
          emit(
            SendProductConteoFailure(
              response.result?.msg ?? 'Error al enviar el producto',
            ),
          );
          return;
        }
        // actualizamos el estado del producto en la bd
        await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
          event.productExist.orderId ?? 0,
          event.productExist.productId ?? 0,
          'is_done_item',
          1,
          event.productExist.idMove.toString(),
          event.productExist.locationId.toString(),
        );
        emit(SendProductConteoSuccess(response));
      }
    } catch (e, s) {
      debugPrint("❌ Error en _onLoadCurrentProductEvent: $e, $s");
    }
  }

  //metodo para validar si el producto que voy a enviar ya fue enviado
  Future<CountedLine?> validateProductSentEvent(ConteoItem product) async {
    try {
      debugPrint(
        "locationID: ${product.locationId} productID: ${product.productId} loteID: ${product.loteId}",
      );

      final productosEnvidos = lineasContadas
          .where((p) => p.isDoneItem == 1)
          .toList();

      // Buscar directamente en las líneas contadas
      final existingProduct = productosEnvidos.firstWhereOrNull(
        (p) =>
            p.productId == product.productId &&
            p.locationId == product.locationId &&
            (p.lotId ?? 0) == (product.loteId ?? 0),
      );

      // La lógica de validación se vuelve simple y directa:
      // Si se encontró el producto y su `idMove` no es nulo ni 0, devuelve true.
      if (existingProduct != null &&
          existingProduct.idMove != null &&
          existingProduct.idMove != 0) {
        return existingProduct; // Producto ya fue enviado
      }
    } catch (e, s) {
      debugPrint("❌ Error en _onValidateProductSentEvent: $e, $s");
    }
    return null;
  }

  //metodo paara validar si el producto que voy a enviar ya esta en el listado de por hacer
  Future<CountedLine?> validateProductPorHacerEvent(ConteoItem product) async {
    try {
      debugPrint(
        "locationID: ${product.locationId} productID: ${product.productId} loteID: ${product.loteId}",
      );

      final productosPorHacer = lineasContadas
          .where((p) => p.isDoneItem != 1)
          .toList();

      // Buscar directamente en las líneas contadas
      final existingProduct = productosPorHacer.firstWhereOrNull(
        (p) =>
            p.productId == product.productId &&
            p.locationId == product.locationId &&
            (p.lotId ?? 0) == (product.loteId ?? 0),
      );

      // La lógica de validación se vuelve simple y directa:
      // Si se encontró el producto y su `idMove` no es nulo ni 0, devuelve true.
      if (existingProduct != null &&
          existingProduct.idMove != null &&
          existingProduct.idMove != 0) {
        return existingProduct; // Producto ya fue enviado
      }
    } catch (e, s) {
      debugPrint("❌ Error en _onValidateProductSentEvent: $e, $s");
    }
    return null;
  }

  /// Productos que la orden permite agregar como nuevos según su
  /// `filterType`:
  /// - general / location: todo el catálogo.
  /// - category: productos de las categorías de la orden.
  /// - product: productos de la orden.
  /// - combined: unión de los dos anteriores.
  /// Otro valor: ninguno.
  FiltroCatalogo get filtroProductosNuevo {
    final ids = {
      for (final p in productosOrdenConteo)
        if (p.id != null) p.id!,
    };
    final categorias = {
      for (final c in categoriasConteo)
        if (c.name != null) c.name!,
    };
    switch (ordenConteo.filterType) {
      case 'general':
      case 'location':
        return FiltroCatalogo.todos;
      case 'category':
        return FiltroCatalogo(categorias: categorias);
      case 'product':
        return FiltroCatalogo(productIds: ids);
      case 'combined':
        return FiltroCatalogo(productIds: ids, categorias: categorias);
      default:
        return const FiltroCatalogo(productIds: {});
    }
  }

  /// Producto escaneado en "nuevo producto": consulta indexada (barcode,
  /// código o código alterno) y, si no, los códigos de la orden. `null` si no
  /// existe o la orden no permite agregarlo.
  Future<Product?> buscarProductoEscaneado(String codigo) async {
    final repo = db.productoInventarioRepository;
    var producto = await repo.getByCodigo(
      codigo,
      ubicacionPreferida: currentUbication?.id,
    );
    if (producto == null) {
      final scan = codigo.trim().toLowerCase();
      final barcode = listAllOfBarcodes.firstWhereOrNull(
        (b) => b.barcode?.toString().toLowerCase() == scan,
      );
      if (barcode?.idProduct != null) {
        producto = await repo.getProductById(barcode!.idProduct!);
      }
    }
    if (producto == null || !filtroProductosNuevo.incluye(producto)) {
      return null;
    }
    return producto;
  }

  Future<List<Product>> _paginaDeProductos(String query, int offset) =>
      db.productoInventarioRepository.buscar(
        query: query,
        filtro: filtroProductosNuevo,
        // Filas de stock: el lote de la fila elegida se preselecciona.
        porProducto: false,
        ubicacionPrimero: currentUbication?.id,
        limit: _paginaProductos,
        offset: offset,
      );

  void _onSearchProductEvent(
    SearchProductEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      final busqueda = ++_busquedaProductos;
      emit(SearchLoading());
      // Debounce: si llega otra tecla, restartable cierra este emitter.
      if (event.query.isNotEmpty) {
        await Future.delayed(const Duration(milliseconds: 250));
        if (emit.isDone) return;
      }

      final pagina = await _paginaDeProductos(event.query, 0);
      if (emit.isDone || busqueda != _busquedaProductos) return;

      _queryProductos = event.query;
      productosFiltersSearch = pagina;
      hayMasProductos = pagina.length == _paginaProductos;
      emit(SearchProductSuccess(productosFiltersSearch));
    } catch (e, s) {
      debugPrint('❌ Error en SearchProductEvent: $e\n$s');
      emit(SearchFailure(e.toString()));
    }
  }

  void _onLoadMoreProductsEvent(
    LoadMoreProductsConteoEvent event,
    Emitter<ConteoState> emit,
  ) async {
    if (!hayMasProductos) return;
    final busqueda = _busquedaProductos;
    try {
      final pagina = await _paginaDeProductos(
        _queryProductos,
        productosFiltersSearch.length,
      );
      if (busqueda != _busquedaProductos) return;
      productosFiltersSearch = [...productosFiltersSearch, ...pagina];
      hayMasProductos = pagina.length == _paginaProductos;
      emit(SearchProductSuccess(productosFiltersSearch));
    } catch (e, s) {
      debugPrint('❌ Error en LoadMoreProductsConteoEvent: $e\n$s');
    }
  }

  void _onSearchLocationEvent(
    SearchLocationEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      emit(SearchLoading());
      if (_ubicacionesDeOrden) {
        // Ubicaciones de la orden: pocas, se filtran en memoria.
        final query = event.query.toLowerCase();
        _ubicacionesOrdenBusqueda = query.isEmpty
            ? List.of(_ubicacionesOrden)
            : _ubicacionesOrden.where((location) {
                final name = (location.name ?? '').toLowerCase();
                final barcode = (location.barcode ?? '').toLowerCase();
                return name.contains(query) || barcode.contains(query);
              }).toList();
        _versionOrden++;
      } else {
        final vigente = await paginadorUbicaciones.buscar(
          query: event.query,
          filtro: _filtroMaestra,
        );
        if (!vigente || emit.isDone) return;
      }
      emit(SearchLocationSuccess(ubicacionesFiltersSearch));
    } catch (e, s) {
      debugPrint('Error en el SearchLocationEvent: $e, $s');
      emit(SearchFailure(e.toString()));
    }
  }

  void _onLoadMoreUbicaciones(
    LoadMoreUbicacionesConteoEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      if (!_ubicacionesDeOrden && await paginadorUbicaciones.cargarMas()) {
        emit(SearchLocationSuccess(ubicacionesFiltersSearch));
      }
    } catch (e, s) {
      debugPrint('Error en LoadMoreUbicacionesConteoEvent: $e, $s');
    }
  }

  /// Ubicación escaneada en "nuevo producto". Con ubicaciones de la orden se
  /// busca entre ellas; con la maestra, consulta indexada validada contra
  /// el almacén de la orden (filterType general). `null` si no existe o no
  /// está permitida.
  Future<ResultUbicaciones?> buscarUbicacionEscaneada(String codigo) async {
    final scan = codigo.trim().toLowerCase();
    if (scan.isEmpty) return null;
    if (_ubicacionesDeOrden) {
      return _ubicacionesOrden.firstWhereOrNull(
        (u) => u.barcode?.toLowerCase() == scan,
      );
    }
    final filtro = _filtroMaestra;
    if (filtro.vacio) return null;
    final ubicacion = await paginadorUbicaciones.porBarcode(scan);
    if (ubicacion == null || !filtro.incluye(ubicacion)) return null;
    return ubicacion;
  }

  void _onLoadNewProductEvent(
    LoadNewProductEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      emit(LoadNewProductLoading());

      // Cada vez que se abre "nuevo producto" se parte de cero: nada de la
      // orden anterior (listas, búsquedas ni selección) debe quedar cargado.
      currentUbication = null;
      currentNewProduct = null;
      searchControllerLocation.clear();
      searchControllerProducts.clear();
      _aplicarFiltrosUbicaciones();
      _busquedaProductos++;
      productosFiltersSearch = [];
      hayMasProductos = false;

      final filterType = ordenConteo.filterType;

      // Productos: se consultan en SQLite al buscar o escanear. Solo se
      // avisa si el catálogo está vacío (no se descargó).
      final catalogo = await db.productoInventarioRepository.buscar(limit: 1);
      if (catalogo.isEmpty) {
        emit(GetProductsFailure('No se encontraron productos'));
      }

      // Maestra de ubicaciones: solo cuando la orden no restringe ubicaciones.
      if (filterType == 'category' ||
          filterType == 'product' ||
          filterType == 'general') {
        add(GetLocationsConteoEvent());
      }

      debugPrint("filterType: $filterType");
      debugPrint("ubicacionesFilters: ${ubicacionesFilters.length}");

      emit(LoadNewProductSuccess());
    } catch (e) {
      emit(
        LoadNewProductFailure(
          'Error al cargar los datos para el nuevo producto',
        ),
      );
    }
  }

  /// Prepara las ubicaciones de "nuevo producto" para la orden actual: las
  /// de la orden (location/combined) quedan en memoria; la maestra
  /// (category/product/general) se consulta en SQLite al buscar.
  void _aplicarFiltrosUbicaciones() {
    _resetUbicaciones();
    if (_ubicacionesDeOrden) {
      _ubicacionesOrden = _ubicacionesDeLaOrden();
      _ubicacionesOrdenBusqueda = List.of(_ubicacionesOrden);
    }
  }

  List<ResultUbicaciones> _ubicacionesDeLaOrden() {
    return ubicacionesConteo.map((allowed) {
      return ResultUbicaciones(
        id: allowed.id ?? 0,
        name: allowed.name ?? '',
        barcode: allowed.barcode ?? '',
        locationId: allowed.id ?? 0,
        locationName: allowed.name ?? '',
        idWarehouse: 0,
        warehouseName: '',
      );
    }).toList();
  }

  /// Primera página de la maestra de ubicaciones (solo para los filterType
  /// que la usan). Falla solo si no hay ninguna ubicación descargada.
  void _onLoadLocations(
    GetLocationsConteoEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      emit(LoadLocationsLoading());
      final hayUbicaciones =
          (await db.ubicacionesRepository.buscar(limit: 1)).isNotEmpty;
      maestraUbicacionesLista = hayUbicaciones;
      if (!hayUbicaciones) {
        emit(LoadLocationsFailure('No se encontraron ubicaciones'));
        return;
      }
      if (!_ubicacionesDeOrden) {
        await paginadorUbicaciones.buscar(filtro: _filtroMaestra);
      }
      emit(LoadLocationsSuccess(ubicacionesFiltersSearch));
    } catch (e, s) {
      emit(LoadLocationsFailure('Error al cargar las ubicaciones'));
      debugPrint('Error en el fetch de ubicaciones: $e=>$s');
    }
  }

  void _onDeleteProductConteoEvent(
    DeleteProductConteoEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      emit(DeleteProductConteoLoading());

      //validamos si el producto es nuevo o original

      if (event.currentProduct.isOriginal == 1) {
        final response = await _repository.deleteInfoProductConteo(
          false,
          event.currentProduct.idMove ?? 0,
        );

        if (response.result?.code == 200) {
          await db.productoOrdenConteoRepository.deleteInfoProductConteo(
            event.currentProduct,
          );
          //actualizamos la lista de productos contados
          add(
            LoadConteoAndProductsEvent(
              ordenConteoId: event.currentProduct.orderId ?? 0,
            ),
          );

          emit(DeleteProductConteoSuccess());
          //borramos el producto de la base de datos
        } else {
          emit(
            DeleteProductConteoFailure(
              response.result?.msg ?? 'Error al eliminar el producto',
            ),
          );
        }
      } else {
        //el producto es nuevo solo lo borramos de la bd
        final response = await _repository.deleteProductConteo(
          false,
          event.currentProduct.idMove ?? 0,
        );

        if (response.result?.code == 200) {
          await db.productoOrdenConteoRepository.deleteProductConteo(
            event.currentProduct,
          );
          //actualizamos la lista de productos contados
          add(
            LoadConteoAndProductsEvent(
              ordenConteoId: event.currentProduct.orderId ?? 0,
            ),
          );

          emit(DeleteProductConteoSuccess());
          //borramos el producto de la base de datos
        } else {
          emit(
            DeleteProductConteoFailure(
              response.result?.msg ?? 'Error al eliminar el producto',
            ),
          );
        }
      }
    } catch (e, s) {
      debugPrint('Error al eliminar el producto: $e, $s');
      emit(DeleteProductConteoFailure('Error al eliminar el producto'));
    }
  }

  void _onSendProductConteoEvent(
    SendProductConteoEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      emit(SendProductConteoLoading());

      debugPrint("SendProductConteoEvent: cantidad: ${event.cantidad}");

      int userId = await PrefUtils.getUserId();
      //verificamos si el producto actual tiene lote
      if (event.currentProduct.productTracking == "lot" &&
          currentProductLote == null) {
        emit(SendProductConteoFailure('Debe seleccionar un lote para enviar'));
        return;
      }

      DateFormat formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
      String formattedDate = formatter.format(DateTime.now());

      //calculamos la diferencia de tiempo
      if (dateInicio == "" || dateInicio == null) {
        dateInicio = DateTime.now().toString();
      }
      if (dateFin == "" || dateFin == null) {
        dateFin = DateTime.now().toString();
      }
      DateTime dateStart = DateTime.parse(dateInicio);
      DateTime dateEnd = DateTime.parse(dateFin);

      var difference = dateEnd.difference(dateStart);
      int time = difference.inSeconds;

      //construimos el producto a enviar
      final productSend = ConteoItem(
        lineId: event.currentProduct.idMove.toString(),
        orderId: ordenConteo.id ?? 0,
        productId: event.currentProduct.productId ?? 0,
        quantityCounted: event.cantidad,
        observation: 'Sin novedad',
        timeLine: time == 0 || time == null ? 5 : time,
        fechaTransaccion: formattedDate,
        idOperario: userId,
        locationId: event.isNewProduct
            ? currentUbication?.id ?? 0
            : event.currentProduct.locationId,
        loteId: currentProductLote?.id,
      );

      //validamos ei el producro esta en el listado de por hacer
      final productIsPorHacer = await validateProductPorHacerEvent(productSend);

      if (productIsPorHacer?.productId != null) {
        final productSendPorHacer = ConteoItem(
          lineId: productIsPorHacer?.idMove.toString() ?? '',
          orderId: ordenConteo.id ?? 0,
          productId: productIsPorHacer?.productId ?? 0,
          quantityCounted: event.cantidad,
          observation: 'Sin novedad',
          timeLine: time == 0 || time == null ? 5 : time,
          fechaTransaccion: formattedDate,
          idOperario: userId,
          locationId: productIsPorHacer?.locationId,
          loteId: currentProductLote?.id,
        );

        //actualizamos tiempo del producto
        await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
          ordenConteo.id ?? 0,
          productSendPorHacer.productId,
          'time',
          5,
          productSendPorHacer.lineId.toString(),
          productSendPorHacer.locationId.toString(),
        );

        final response = await _repository.sendProductConteo(
          true,
          productSendPorHacer,
        );

        if (response.result?.code == 200) {
          //validamso si el producto tiene lote para guardarlo con el lote que seleccionamos
          if (event.currentProduct.productTracking == "lot") {
            //actualizamos el lote del producto en la bd
            await db.productoOrdenConteoRepository
                .setFieldTableProductOrdenConteo(
                  ordenConteo.id ?? 0,
                  productSendPorHacer.productId,
                  'lot_id',
                  currentProductLote?.id ?? 0,
                  productSendPorHacer.lineId.toString(),
                  productSendPorHacer.locationId.toString(),
                );

            await db.productoOrdenConteoRepository
                .setFieldTableProductOrdenConteo(
                  ordenConteo.id ?? 0,
                  productSendPorHacer.productId,
                  'lot_name',
                  currentProductLote?.name ?? '',
                  productSendPorHacer.lineId.toString(),
                  productSendPorHacer.locationId.toString(),
                );
          }
          //actualzamos la cantidad del producto en la bd
          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                ordenConteo.id ?? 0,
                productSendPorHacer.productId,
                "quantity_counted",
                productSendPorHacer.quantityCounted ?? 0,
                productSendPorHacer.lineId.toString(),
                productSendPorHacer.locationId.toString(),
              );

          // actualizamos el estado del producto en la bd
          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                ordenConteo.id ?? 0,
                productSendPorHacer.productId,
                'is_done_item',
                1,
                productSendPorHacer.lineId.toString(),
                productSendPorHacer.locationId.toString(),
              );

          await db.ordenRepository.incrementNumeroItemsContados(
            ordenConteo.id ?? 0,
          );
        }

        emit(SendProductConteoSuccess(response));

        return;
      }

      //validamos si el producto ya fue enviado
      final productIsSent = await validateProductSentEvent(productSend);

      if (productIsSent?.productId != null) {
        emit(ProductAlreadySentState(event.currentProduct, productIsSent!));
        return;
      }

      //lo convertimos en entero
      //actualizamos el tiempo del producto
      await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
        productSend.orderId,
        productSend.productId,
        'time',
        time,
        productSend.lineId.toString(),
        productSend.locationId.toString(),
      );

      //enviamos el producto al wms
      final response = await _repository.sendProductConteo(true, productSend);

      if (response.result?.code == 200) {
        //validamso si el producto tiene lote para guardarlo con el lote que seleccionamos
        if (event.currentProduct.productTracking == "lot") {
          //actualizamos el lote del producto en la bd
          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                productSend.orderId,
                productSend.productId,
                'lot_id',
                currentProductLote?.id ?? 0,
                productSend.lineId.toString(),
                productSend.locationId.toString(),
              );

          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                productSend.orderId,
                productSend.productId,
                'lot_name',
                currentProductLote?.name ?? '',
                productSend.lineId.toString(),
                productSend.locationId.toString(),
              );
        }

        //si el producto es nuevo
        if (event.isNewProduct) {
          //creamos y guardamos el producto en la base de datos

          final newPorductBD = CountedLine(
            id: response.result?.result?[0].lineId ?? 0,
            idMove: response.result?.result?[0].lineId ?? 0,
            orderId: response.result?.data?.orderId ?? 0,
            productId: response.result?.result?[0].productId ?? 0,
            productName: event.currentProduct.productName,
            productCode: event.currentProduct.productCode,
            time: 5,
            categoryName: event.currentProduct.categoryName,
            lotId: currentProductLote?.id ?? 0,
            lotName: currentProductLote?.name ?? '',
            productBarcode: event.currentProduct.productBarcode,
            quantityCounted: event.cantidad ?? 0,
            locationId: currentUbication?.id ?? 0,
            locationName: currentUbication?.name ?? '',
            locationBarcode: currentUbication?.barcode ?? '',
            productTracking: event.currentProduct.productTracking ?? '',
            isDoneItem: 1, //marcamos el producto como enviado
            observation: 'Sin novedad',
            isSelected: 1,
            isSeparate: 0,
            productIsOk: 1,
            isQuantityIsOk: 1,
            isLocationIsOk: 1,
            weight: event.currentProduct.weight ?? 0,
            uom: event.currentProduct.uom ?? '',
            useExpirationDate: event.currentProduct.useExpirationDate,
          );

          await db.productoOrdenConteoRepository.addNewProductConteo(
            newPorductBD,
          );

          //como es un producto nuevo tenemos que aumentar +1 la cantidad de  numero_items_contados y numero_lineas
          await db.ordenRepository.incrementNumeroItemsContados(
            ordenConteo.id ?? 0,
          );
          await db.ordenRepository.incrementNumeroLineas(ordenConteo.id ?? 0);
        } else {
          //actualzamos la cantidad del producto en la bd
          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                productSend.orderId,
                productSend.productId,
                "quantity_counted",
                productSend.quantityCounted ?? 0,
                productSend.lineId.toString(),
                currentProduct.locationId.toString(),
              );

          // actualizamos el estado del producto en la bd
          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                productSend.orderId,
                productSend.productId,
                'is_done_item',
                1,
                productSend.lineId.toString(),
                productSend.locationId.toString(),
              );

          await db.ordenRepository.incrementNumeroItemsContados(
            ordenConteo.id ?? 0,
          );
        }

        emit(SendProductConteoSuccess(response));
      } else {
        emit(
          SendProductConteoFailure(
            response.result?.msg ?? 'Error al enviar el producto',
          ),
        );
      }
    } catch (e, s) {
      debugPrint('Error al enviar el producto: $e, $s');
      emit(SendProductConteoFailure('Error al enviar el producto'));
    }
  }

  void _onCreateLoteProduct(
    CreateLoteProduct event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      emit(CreateLoteProductLoading());
      final result = await getIt<CrearLoteInventario>()(
        CrearLoteInventarioParams(
          productId: currentProduct.productId ?? 0,
          nameLote: event.nameLote,
          fechaCaducidad: event.fechaCaducidad,
          priorityExpiration: event.priorityExpiration,
        ),
      );

      final response = result.fold(
        (failure) => throw Exception(failure.message),
        (resultado) => resultado,
      );

      if (response.code == 200) {
        // Creamos el objeto del nuevo lote
        final newLote =
            _loteToLegacy(response.lote ?? const LoteProductoInventario());

        // 1. Agregamos el nuevo lote SOLO a la lista principal
        listLotesProduct.add(newLote);

        listLotesProductFilters = List.from(listLotesProduct);

        currentProductLote = newLote;
        loteIsOk = true;
        dateLoteController.clear();
        newLoteController.clear();

        // Limpiamos el controlador de búsqueda si reiniciamos la lista
        searchControllerLote.clear();

        add(SelectecLoteEvent(currentProductLote!));
        emit(CreateLoteProductSuccess());
      } else {
        emit(
          CreateLoteProductFailure(
            response.msg ??
                'Error al crear el lote contactarse con el administrador',
            response.code ?? 0,
          ),
        );
      }
    } catch (e, s) {
      emit(CreateLoteProductFailure('Error al crear el lote', 400));
      debugPrint('Error en el _onCreateLoteProduct: $e, $s');
    }
  }

  void _onSearchLoteEvent(
    SearchLotevent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      listLotesProductFilters = listLotesProduct;
      final query = event.query.toLowerCase();
      if (query.isEmpty) {
        listLotesProductFilters = listLotesProduct;
      } else {
        listLotesProductFilters = listLotesProduct.where((lotes) {
          return lotes.name?.toLowerCase().contains(query) ?? false;
        }).toList();
      }
      emit(SearchLoteSuccess(listLotesProductFilters));
    } catch (e, s) {
      debugPrint('Error en el SearchLocationEvent: $e, $s');
      emit(SearchFailure(e.toString()));
    }
  }

  void _onChangeLoteIsOkEvent(
    SelectecLoteEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      currentProductLote = event.lote;
      loteIsOk = true;
      isLoteOk = true;
      add(
        ChangeIsOkQuantity(
          currentProduct.orderId ?? 0,
          true,
          currentProduct.productId ?? 0,
          currentProduct.idMove ?? 0,
        ),
      );
      quantityIsOk = true;

      emit(ChangeLoteIsOkState(loteIsOk));
    } catch (e, s) {
      debugPrint('Error en el SelectecLoteEvent de inventario $s ->$e');
    }
  }

  //*metodo para obtener todos los lotes de un producto
  void _onGetLotesProduct(
    GetLotesProduct event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      emit(GetLotesProductLoading());

      // Siempre obtener los lotes frescos del servidor
      final result = await getIt<GetLotesProducto>()(
          GetLotesProductoParams(productId: currentProduct.productId ?? 0));

      final response = result.fold(
        (failure) => throw Exception(failure.message),
        (lotes) => lotes.map(_loteToLegacy).toList(),
      );

      listLotesProduct = response;
      listLotesProductFilters = response;
      emit(GetLotesProductSuccess(response));
    } catch (e, s) {
      emit(GetLotesProductFailure('Error al obtener los lotes del producto'));
      debugPrint('Error en _onGetLotesProduct: $e\n$s');
    }
  }

  //*evento para obtener los barcodes de un producto por paquete
  void _onFetchBarcodesProductEvent(
    FetchBarcodesProductEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      listOfBarcodes.clear();

      if (event.isNewProduct) {
        listOfBarcodes = await db.barcodesPackagesRepository
            .getBarcodesProductNotMove(
              currentProduct.orderId ?? 0,
              currentProduct.productId ?? 0,
              'orden',
            );
      } else {
        listOfBarcodes = await db.barcodesPackagesRepository.getBarcodesProduct(
          currentProduct.orderId ?? 0,
          currentProduct.productId ?? 0,
          currentProduct.idMove ?? 0,
          'orden',
        );
      }
      debugPrint("listOfBarcodes: ${listOfBarcodes.length}");
      //imprimir todos los barcodes
    } catch (e, s) {
      debugPrint("❌ Error en _onFetchBarcodesProductEvent: $e, $s");
    }
    emit(BarcodesProductLoadedState(listOfBarcodes: listOfBarcodes));
  }

  //*evento para aumentar la cantidad
  void _onAddQuantitySeparateEvent(
    AddQuantitySeparate event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      quantitySelected = quantitySelected + event.quantity;
      await db.productoOrdenConteoRepository.updateCantidadContada(
        productId: event.productId,
        orderId: event.idOrder,
        cantidad: quantitySelected,
        idMove: currentProduct.idMove.toString(),
      );
      emit(ChangeQuantitySeparateStateSuccess(quantitySelected));
    } catch (e, s) {
      emit(ChangeQuantitySeparateStateError('Error al aumentar cantidad'));
      debugPrint("❌ Error en el AddQuantitySeparate $e ->$s");
    }
  }

  //*evento para ver la cantidad
  void _onShowQuantityEvent(
    ShowQuantityEvent event,
    Emitter<ConteoState> emit,
  ) {
    try {
      viewQuantity = !viewQuantity;
      emit(ShowQuantityState(viewQuantity));
    } catch (e, s) {
      debugPrint("❌ Error en _onShowQuantityEvent: $e, $s");
    }
  }

  void products() {
    try {
      //metodo para obtener todos los productos similares que estan en la misma ubicacion del producto actual y hacerlo con un set para que no se repitan y luego convertirlo en una lista
      Set<String> productsSet = {};
      for (var product in lineasContadas) {
        if (product.locationId == currentProduct.locationId) {
          productsSet.add(product.productName ?? '');
        }
      }
      listOfProductsName = productsSet.toList();
    } catch (e, s) {
      debugPrint("❌ Error en el products $e ->$s");
    }
  }

  //*evento para reiniciar los valores
  void _onResetValuesEvent(ResetValuesEvent event, Emitter<ConteoState> emit) {
    scannedValue1 = '';
    scannedValue2 = '';
    scannedValue3 = '';
    scannedValue5 = '';
    scannedValue6 = '';

    isLocationOk = true;
    isProductOk = true;
    isLocationDestOk = true;
    isQuantityOk = true;
    isLoteOk = true;

    locationIsOk = false;
    productIsOk = false;
    locationDestIsOk = false;
    quantityIsOk = false;
    ubicacionExpanded = '';
    currentProduct = CountedLine();
    oldLocation = '';

    listOfProductsName = [];
    quantitySelected = 0;

    loteIsOk = false;
    currentProductLote = null;
    listLotesProduct.clear();
    listLotesProductFilters.clear();
    dateInicio = '';
    dateFin = '';
    scannedValue4 = '';
    viewQuantity = false;
    listOfBarcodes.clear();

    searchControllerLocation.clear();
    currentUbication = null;
    currentNewProduct = null;

    if (event.resetAll == true) {
      _resetUbicaciones();
      productosFiltersSearch = [];
      hayMasProductos = false;
    }

    if (event.isLoading == true) {
      emit(ResetValuesLoadingState());
    } else {
      emit(ResetValuesState());
    }
  }

  void _onExpandLocationEvent(
    ExpandLocationEvent event,
    Emitter<ConteoState> emit,
  ) {
    ubicacionExpanded = event.ubicacion;
    debugPrint('Ubicacion expandida: $ubicacionExpanded');
    emit(ExpandLocationState(ubicacionExpanded));
  }

  void _onChangeProductIsOkEvent(
    ChangeProductIsOkEvent event,
    Emitter<ConteoState> emit,
  ) async {
    if (event.productIsOk) {
      //si el producto es nuevo entonces no guardamos registros
      if (event.isNewProduct == false) {
        //todo actualizamos la entrada a true
        await db.ordenRepository.updateField(event.idOrder, "is_selected", 1);

        await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
          event.idOrder,
          event.productId,
          "is_selected",
          1,
          currentProduct.idMove.toString(),
          currentProduct.locationId.toString(),
        );

        //actualizamos el producto a true
        await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
          event.idOrder,
          event.productId,
          "product_is_ok",
          1,
          event.idMove.toString(),
          currentProduct.locationId.toString(),
        );
        //actualizamos la cantidad separada
        await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
          event.idOrder,
          event.productId,
          "quantity_counted",
          event.quantity,
          event.idMove.toString(),
          currentProduct.locationId.toString(),
        );
      } else {
        currentProduct = CountedLine();
        currentProduct = CountedLine(
          productId: event.productSelect.productId,
          orderId: ordenConteo.id,
          idMove: event.idMove,
          locationId: event.productSelect.locationId,
          locationName: event.productSelect.locationName,
          productTracking: event.productSelect.tracking,
          productName: event.productSelect.name,
          productCode: event.productSelect.code,
          productBarcode: event.productSelect.barcode,
          lotId: event.productSelect.lotId,
          lotName: event.productSelect.lotName,
          uom: event.productSelect.uom,
          fechaVencimiento: event.productSelect.expirationDate,
          weight: event.productSelect.weight,
          categoryName: event.productSelect.category,
          useExpirationDate: event.productSelect.useExpirationDate,
        );

        //valdiamos si tiene lote para traerlos
        if (currentProduct.productTracking == "lot") {
          add(
            GetLotesProduct(isManual: true, idLote: currentProduct.lotId ?? 0),
          );
        }
        add(FetchBarcodesProductEvent(true));
      }
    }
    productIsOk = event.productIsOk;
    if (currentProduct.productTracking != "lot") {
      add(
        ChangeIsOkQuantity(event.idOrder, true, event.productId, event.idMove),
      );
    }
    emit(ChangeProductOrderIsOkState(productIsOk));
  }

  void _onChangeQuantitySelectedEvent(
    ChangeQuantitySeparate event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      if (event.quantity > 0.0) {
        quantitySelected = event.quantity;
        if (event.isNewProduct == false) {
          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                event.idOrder,
                event.productId,
                "quantity_counted",
                event.quantity,
                event.idMove.toString(),
                currentProduct.locationId.toString(),
              );
        }
      }
      emit(ChangeQuantitySeparateState(quantitySelected));
    } catch (e, s) {
      debugPrint('Error en _onChangeQuantitySelectedEvent: $e, $s');
    }
  }

  void _onChangeLocationIsOkEvent(
    ChangeLocationIsOkEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      if (isLocationOk) {
        //si el producto es nuevo entonces no guardamos registros
        if (event.isNewProduct == false) {
          dateInicio = DateTime.now().toString();
          //actualizmso valor de fecha inicio
          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                event.orden,
                event.productId,
                'date_start',
                dateInicio,
                event.idMove.toString(),
                currentProduct.locationId.toString(),
              );

          await db.productoOrdenConteoRepository
              .setFieldTableProductOrdenConteo(
                event.orden,
                event.productId,
                'is_location_is_ok',
                1,
                event.idMove.toString(),
                currentProduct.locationId.toString(),
              );
        } else {
          //asignamos el valor de la ubicacion actual cuando el producto es nuevo
          currentUbication = ResultUbicaciones();
          currentUbication = event.locationSelect;
        }

        locationIsOk = true;
        emit(ChangeLocationIsOkState(locationIsOk));
      }
    } catch (e, s) {
      debugPrint("❌ Error en el ChangeLocationIsOkEvent $e ->$s");
    }
  }

  void _onChangeQuantityIsOkEvent(
    ChangeIsOkQuantity event,
    Emitter<ConteoState> emit,
  ) async {
    if (event.isOk) {
      await db.productoOrdenConteoRepository.setFieldTableProductOrdenConteo(
        event.idOrder,
        event.productId,
        "is_quantity_is_ok",
        1,
        event.idMove.toString(),
        currentProduct.locationId.toString(),
      );
    }
    quantityIsOk = event.isOk;
    emit(ChangeIsOkState(event.isOk));
  }

  //* evento para cargar la configuracion del usuario
  void _onLoadConfigurationsUserEvent(
    LoadConfigurationsUserConteo event,
    Emitter<ConteoState> emit,
  ) async {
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

  void getPosicions() {
    try {
      // Usar un Set para evitar duplicados automáticamente
      Set<String> positionsSet = {};
      // Usamos un filtro para no tener que comprobar locationId en cada iteración
      for (var product in lineasContadas) {
        // Solo añadimos locationId si no es nulo ni vacío
        String locationName = product.locationName ?? '';
        if (locationName.isNotEmpty) {
          positionsSet.add(locationName);
        }
      }

      // Convertimos el Set a lista si es necesario
      positionsOrigen = positionsSet.toList();
    } catch (e, s) {
      debugPrint("❌ Error en getPosicions: $e -> $s");
    }
  }

  //metodo para cargar el producto actual
  void _onLoadCurrentProductEvent(
    LoadCurrentProductEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      currentProduct = CountedLine();

      ///mandamos a traer el producto actual de la bd para cargarlo
      final productBD = await db.productoOrdenConteoRepository.getProductoById(
        event.currentProduct.productId ?? 0,
        event.currentProduct.idMove,
        event.currentProduct.orderId ?? 0,
        event.currentProduct.locationId ?? 0,
      );

      //actualizamos las variables de estado segun el producto actual

      locationIsOk = false;
      productIsOk = false;
      // locationIsOk = productBD?.isLocationIsOk == 1 ? true : false;
      // productIsOk = productBD?.productIsOk == 1 ? true : false;

      debugPrint('Variable locationIsOk: $locationIsOk');
      debugPrint('Variable productIsOk: $productIsOk');
      debugPrint('Variable quantityIsOk: $quantityIsOk');

      currentProduct = productBD ?? CountedLine();
      debugPrint('Producto actual db: ${currentProduct.toMap()}');
      products();
      add(FetchBarcodesProductEvent(false));
      //validamos si el producto tiene lote
      if (currentProduct.productTracking == "lot") {
        add(
          GetLotesProduct(isManual: true, idLote: currentProduct.lotId ?? 0),
        );
      } else {
        if (productIsOk && locationIsOk && loteIsOk) {
          quantityIsOk = true;
        } else {
          // quantityIsOk = false;
          quantityIsOk = productBD?.isQuantityIsOk == 1 ? true : false;
        }
      }
      emit(LoadCurrentProductSuccess(currentProduct));
    } catch (e, s) {
      emit(LoadCurrentProductError('Error al cargar el producto actual'));
      debugPrint("❌ Error en el LoadCurrentProductEvent $e ->$s");
    }
  }

  void _onValidateFields(ValidateFieldsEvent event, Emitter<ConteoState> emit) {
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
        case 'lote':
          scannedValue4 = '';
          isLoteOk = event.isOk;
          break;
      }
      emit(ValidateFieldsStateSuccess(event.isOk));
    } catch (e, s) {
      emit(ValidateFieldsStateError('Error al validar campos'));
      debugPrint("❌ Error en el ValidateFieldsEvent $e ->$s");
    }
  }

  void _onGetConteosFromDBEvent(
    GetConteosFromDBEvent event,
    Emitter<ConteoState> emit,
  ) async {
    emit(ConteoFromDBLoading());
    try {
      ordenesDeConteo.clear();
      ordenesDeConteoOriginals.clear();
      final response = await db.ordenRepository.getAllOrdenes();

      if (response.isNotEmpty) {
        ordenesDeConteo = response;
        ordenesDeConteoOriginals = response;

        emit(ConteoFromDBLoaded(ordenesDeConteo));
      } else {
        emit(
          ConteoFromDBError("No se encontraron conteos en la base de datos"),
        );
      }
    } catch (e, s) {
      debugPrint("Error al obtener los conteos desde la BD: $e, $s");
      emit(ConteoFromDBError("Error al obtener los conteos desde la BD: $e"));
    }
  }

  void _onLoadConteoEvent(
    LoadConteoAndProductsEvent event,
    Emitter<ConteoState> emit,
  ) async {
    try {
      // Si cambiamos de orden, descartamos las listas de "nuevo producto"
      // de la orden anterior.
      if (ordenConteo.id != event.ordenConteoId) {
        _resetUbicaciones();
        productosFiltersSearch = [];
        hayMasProductos = false;
        currentUbication = null;
        currentNewProduct = null;
      }

      //obtenemos la orden de conteo desde la bd
      ordenConteo =
          await db.ordenRepository.getOrdenById(event.ordenConteoId ?? 0) ??
          DatumConteo();

      //obtenemos las lineas contadas de esa orden de conteo
      lineasContadas = await db.productoOrdenConteoRepository
          .getProductosAllByOrderId(event.ordenConteoId ?? 0);

      listAllOfBarcodes.clear();
      final responseBarcodes = await db.barcodesPackagesRepository
          .getBarcodesByBatchIdAndType(event.ordenConteoId, 'orden');

      if (responseBarcodes != null) {
        listAllOfBarcodes = responseBarcodes;
      }

      debugPrint("listAllOfBarcodes : ${listAllOfBarcodes.length}");

      for (var barcode in listAllOfBarcodes) {
        debugPrint("barcode: ${barcode.barcode}");
      }

      //obtenemos las ubicaciones de esa orden de conteo
      ubicacionesConteo = await db.ubicacionesConteoRepository
          .getUbicacionesByOrdenId(event.ordenConteoId ?? 0);

      //obtenemos las categorias de esa orden de conteo
      categoriasConteo = await db.categoriasConteoRepository
          .getCategoriasByOrdenId(event.ordenConteoId ?? 0);

      //obtenemos los productos de la orden de conteo
      productosOrdenConteo = await db.productosConteoRepository
          .getProductosByOrdenId(event.ordenConteoId ?? 0);

      getPosicions();

      emit(LoadConteoSuccess(ordenConteo));
    } catch (e, s) {
      debugPrint("Error al cargar el conteo: $e, $s");
      emit(ConteoError("Error al cargar el conteo: $e"));
    }
  }

  void _onGetConteosEvent(
    GetConteosEvent event,
    Emitter<ConteoState> emit,
  ) async {
    emit(ConteoLoading());
    try {
      //borramos todos los registros de losc conteos

      await DataBaseSqlite().deleConteo();
      final response = await _repository.fetchAllConteos(true);

      if ((response.updateVersion ?? false) == true) {
        emit(NeedUpdateVersionState());
      }

      if (response.data?.isNotEmpty ?? false) {
        //agregamos esas ordenes a la bd
        await db.ordenRepository.insertOrUpdateOrdenes(
          response.data as List<DatumConteo>,
        );

        //obtenemos los productos de todas las ordenes de conteo
        final productsToInsert = _getAllProducts(
          response.data as List<DatumConteo>,
        ).toList(growable: false);

        await db.productoOrdenConteoRepository.upsertProductosOrdenConteo(
          productsToInsert,
        );

        //obtenemos los ptoducto de ordenes de conteos que ya fueron contados
        final productsToInsertDone = _getAllProductsDone(
          response.data as List<DatumConteo>,
        ).toList(growable: false);

        await db.productoOrdenConteoRepository.upsertProductosOrdenConteo(
          productsToInsertDone,
        );
        //obtenemos las ubicaciones de todas las ordenes de conteo
        final ubicacionesToInsert = _getAllUbicaciones(
          response.data as List<DatumConteo>,
        ).toList(growable: false);

        await db.ubicacionesConteoRepository.upsertUbicacionesConteo(
          ubicacionesToInsert,
        );

        //obtenemos las categorias de todas las ordenes de conteo
        final categoriasToInsert = _getAllCategories(
          response.data as List<DatumConteo>,
        ).toList(growable: false);

        await db.categoriasConteoRepository.upsertCategoriasConteo(
          categoriasToInsert,
        );

        final productosAllowedToInsert = _getAllAllowedProducts(
          response.data as List<DatumConteo>,
        ).toList(growable: false);

        await db.productosConteoRepository.upsertProductosConteo(
          productosAllowedToInsert,
        );

        //obtenemos los barcodes de todas las ordenes de conteo
        final allBarcodes = _extractAllBarcodes(
          response.data as List<DatumConteo>,
        ).toList(growable: false);
        final allBarcodesDone = _extractAllBarcodesDone(
          response.data as List<DatumConteo>,
        ).toList(growable: false);

        if (allBarcodes.isNotEmpty) {
          // Enviar la lista agrupada a insertBarcodesPackageProduct
          await DataBaseSqlite().barcodesPackagesRepository
              .insertOrUpdateBarcodes(allBarcodes, 'orden');
          await DataBaseSqlite().barcodesPackagesRepository
              .insertOrUpdateBarcodes(allBarcodesDone, 'orden');
        }

        add(GetConteosFromDBEvent());
        emit(ConteoLoaded(response.data as List<DatumConteo>));
      } else {
        emit(ConteoError("No se encontraron conteos"));
      }
    } catch (e, s) {
      debugPrint("Error al obtener los conteos: $e, $s");
      emit(ConteoError("Error al obtener los conteos: $e"));
    }
  }

  Iterable<Barcodes> _extractAllBarcodes(List<DatumConteo> batches) sync* {
    for (final batch in batches) {
      if (batch.countedLines == null) continue;

      for (final product in batch.countedLines!) {
        if (product.productPacking != null) {
          yield* product.productPacking!;
        }
        if (product.otherBarcodes != null) {
          yield* product.otherBarcodes!;
        }
      }
    }
  }

  Iterable<Barcodes> _extractAllBarcodesDone(List<DatumConteo> batches) sync* {
    for (final batch in batches) {
      if (batch.countedLinesDone == null) continue;

      for (final product in batch.countedLinesDone!) {
        if (product.productPacking != null) {
          yield* product.productPacking!;
        }
        if (product.otherBarcodes != null) {
          yield* product.otherBarcodes!;
        }
      }
    }
  }

  Iterable<CountedLine> _getAllProducts(List<DatumConteo> ordenes) sync* {
    for (final orden in ordenes) {
      if (orden.countedLines != null) yield* orden.countedLines!;
    }
  }

  Iterable<CountedLine> _getAllProductsDone(List<DatumConteo> ordenes) sync* {
    for (final orden in ordenes) {
      if (orden.countedLinesDone != null) yield* orden.countedLinesDone!;
    }
  }

  Iterable<Allowed> _getAllUbicaciones(List<DatumConteo> ordenes) sync* {
    for (final orden in ordenes) {
      if (orden.allowedLocations != null) yield* orden.allowedLocations!;
    }
  }

  Iterable<Allowed> _getAllCategories(List<DatumConteo> ordenes) sync* {
    for (final orden in ordenes) {
      if (orden.allowedCategories != null) yield* orden.allowedCategories!;
    }
  }

  Iterable<Allowed> _getAllAllowedProducts(List<DatumConteo> ordenes) sync* {
    for (final orden in ordenes) {
      if (orden.allowedProducts == null) continue;
      for (final producto in orden.allowedProducts!) {
        yield Allowed(
          id: producto.id,
          name: producto.name,
          barcode: producto.barcode,
          ordenConteoId: producto.ordenConteoId ?? orden.id,
        );
      }
    }
  }

  List<ResultUbicaciones> _mapAllowedToResultUbicaciones(
    List<Allowed> allowed,
  ) {
    return allowed
        .map(
          (a) => ResultUbicaciones(
            id: a.id ?? 0,
            name: a.name ?? '',
            barcode: a.barcode ?? '',
            locationId: a.id ?? 0,
            locationName: a.name ?? '',
            idWarehouse: 0,
            warehouseName: '',
          ),
        )
        .toList();
  }

  List<Product> _mapOrderProductsToProduct(List<dynamic> productsOrder) {
    return productsOrder
        .map(
          (product) => Product(
            productId: product.productId,
            name: product.productName,
            code: product.productCode,
            category: product.categoryName,
            lotId: product.lotId,
            lotName: product.lotName,
            barcode: product.productBarcode,
            otherBarcodes: [],
            productPacking: [],
            tracking: product.productTracking,
            useExpirationDate: product.fechaVencimiento?.isNotEmpty ?? true
                ? true
                : false,
            expirationTime: '',
            weight: product.weight,
            weightUomName: '',
            volume: 0,
            volumeUomName: '',
            expirationDate: product.fechaVencimiento,
            uom: product.uom,
            locationId: product.locationId ?? 0,
            locationName: product.locationName ?? '',
            quantity: 0,
          ),
        )
        .toList();
  }

  getProduct() async {
    final productBD = await db.productoOrdenConteoRepository.getProductoById(
      currentProduct.productId ?? 0,
      currentProduct.idMove,
      currentProduct.orderId ?? 0,
      currentProduct.locationId ?? 0,
    );

    debugPrint('productBD: ${productBD?.toMap()}');
  }

  @override
  Future<void> close() {
    newLoteController.dispose();
    searchControllerLote.dispose();
    dateLoteController.dispose();
    searchControllerLocation.dispose();
    searchControllerProducts.dispose();
    return super.close();
  }
  //puente entity → modelo legacy mientras este bloc migra a clean architecture
  LotesProduct _loteToLegacy(LoteProductoInventario lote) => LotesProduct(
        id: lote.id,
        name: lote.name,
        quantity: lote.quantity,
        expirationDate: lote.expirationDate ?? "",
        productId: lote.productId,
        productName: lote.productName,
      );

}
