import 'package:wms_app/core/interfaces/i_vibration_service.dart';
import 'package:wms_app/shared/utils/app_navigation.dart';
import 'package:wms_app/core/interfaces/i_audio_service.dart';
import 'package:wms_app/injection_container.dart';
// ignore_for_file: unrelated_type_equality_checks, use_build_context_synchronously, prefer_is_empty

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/shared/widgets/barcode_scanner_widget.dart';
import 'package:wms_app/shared/widgets/loading_dialog_mixin.dart';
import 'package:wms_app/src/presentation/views/transferencias/models/response_transferencias.dart';
import 'package:wms_app/src/presentation/views/transferencias/modules/transfer-interna/bloc/transferencia_bloc.dart';
import 'package:wms_app/features/user/presentation/bloc/user_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/dialog_loadingPorduct_widget.dart';
import 'package:wms_app/src/presentation/widgets/dialog_error_widget.dart';
import 'package:wms_app/features/picking_cluster/presentation/screens/picking_cluster/widgets/cluster_search_dock.dart';

class Tab2ScreenTrans extends StatefulWidget {
  const Tab2ScreenTrans({
    super.key,
    required this.transFerencia,
  });

  final ResultTransFerencias? transFerencia;

  @override
  State<Tab2ScreenTrans> createState() => _Tab2ScreenTransState();
}

class _Tab2ScreenTransState extends State<Tab2ScreenTrans>
    with LoadingDialogMixin {
  final IAudioService _audioService = getIt<IAudioService>();
  final IVibrationService _vibrationService = getIt<IVibrationService>();
  FocusNode focusNodeBuscar = FocusNode(); //cantidad textformfield

  final TextEditingController _controllerToDo = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String _searchQuery = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // No robar foco si hay un diálogo o pantalla encima de este tab, ni
    // mientras el usuario escribe en el buscador manual (didChangeDependencies
    // se dispara al abrirse el teclado y le quitaría el foco).
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    if (_searchFocusNode.hasFocus) return;
    FocusScope.of(context).requestFocus(focusNodeBuscar);
  }

  @override
  void dispose() {
    focusNodeBuscar.dispose();
    _controllerToDo.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _searchQuery = '');
    focusNodeBuscar.requestFocus();
  }

  List<LineasTransferenciaTrans> _filteredProducts(TransferenciaBloc bloc) {
    final base = bloc.listProductsTransfer.where(
      (p) =>
          (p.isSeparate == 0 || p.isSeparate == null) &&
          (p.isDoneItem == 0 || p.isDoneItem == null),
    );
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return base.toList();
    return base.where((p) {
      final name = p.productName?.toLowerCase() ?? '';
      final code = p.productCode?.toLowerCase() ?? '';
      final barcode = p.productBarcode?.toLowerCase() ?? '';
      return name.contains(query) ||
          code.contains(query) ||
          barcode.contains(query);
    }).toList();
  }

  void validateBarcode(String value, BuildContext context) {
    final bloc = context.read<TransferenciaBloc>();

    // Normalizamos el valor escaneado
    final scan = value.trim().toLowerCase();

    _controllerToDo.clear();
    debugPrint('🔎 Scan barcode: $scan');

    // Filtrar productos válidos: igual que _filteredProducts (selección
    // manual), debe excluir isDoneItem == 1. Si no, un código de barras que
    // coincide con una línea ya lista (p. ej. el remanente de un split)
    // hace que el escaneo tome esa línea en vez de la pendiente y arrastre
    // su cantidad, que no corresponde a lo que hay que separar ahora.
    final listOfProducts = bloc.listProductsTransfer
        .where(
          (p) =>
              (p.isSeparate == 0 || p.isSeparate == null) &&
              (p.isDoneItem == 0 || p.isDoneItem == null),
        )
        .toList();

    /// Función auxiliar para procesar un producto encontrado
    void processProduct(LineasTransferenciaTrans product) {
      // Doble escaneo mientras carga: no apilar otro loading ni navegar dos veces.
      if (isLoadingDialogVisible) return;
      showLoadingDialog('Cargando información del producto...');

      // Eventos de ubicación
      bloc
        ..add(LoadLocations())
        ..add(ValidateFieldsEvent(field: "location", isOk: true))
        ..add(ChangeLocationIsOkEvent(
          int.parse(product.productId),
          product.idTransferencia ?? 0,
          product.idMove ?? 0,
        ));
      // ..add(ClearScannedValueEvent('location'));

      bloc.oldLocation = product.locationId.toString();

      // Eventos de producto
      bloc
        ..add(ValidateFieldsEvent(field: "product", isOk: true))
        ..add(ChangeProductIsOkEvent(
          true,
          int.parse(product.productId),
          product.idTransferencia ?? 0,
          0,
          product.idMove ?? 0,
        ))
        // ..add(ClearScannedValueEvent('product'))
        ..add(ChangeQuantitySeparate(
          0,
          int.parse(product.productId),
          product.idTransferencia ?? 0,
          product.idMove ?? 0,
        ))
        ..add(ChangeIsOkQuantity(
          true,
          int.parse(product.productId),
          product.idTransferencia ?? 0,
          product.idMove ?? 0,
        ))
        ..add(FetchPorductTransfer(product));
      Future.microtask(() => focusNodeBuscar.requestFocus());

      Future.delayed(const Duration(milliseconds: 1000), () {
        if (!mounted) return;
        hideLoadingDialog();
        goToScreen(
          context,
          'scan-product-transfer',
          arguments: [product],
        );
      });

      debugPrint('✅ Producto procesado: ${product.toMap()}');
    }

    // 1️⃣ Buscar producto por código de barras principal
    final product = listOfProducts.firstWhere(
      (p) =>
          p.productBarcode?.toLowerCase() == scan ||
          p.productCode?.toLowerCase() == scan,
      orElse: () => LineasTransferenciaTrans(),
    );

    if (product.idMove != null) {
      processProduct(product);
      return;
    }

    // 2️⃣ Buscar en lista de barcodes asociados
    final barcode = bloc.listAllOfBarcodes.firstWhere(
      (b) => b.barcode?.toLowerCase() == scan,
      orElse: () => Barcodes(),
    );

    if (barcode.barcode != null) {
      final productByBarcode = listOfProducts.firstWhere(
        (p) => p.productId.toString() == barcode.idProduct.toString(),
        orElse: () => LineasTransferenciaTrans(),
      );

      if (productByBarcode.productId != null) {
        processProduct(productByBarcode);
        return;
      }
    }

    _audioService.playErrorSound();
    _vibrationService.vibrate();

    // 3️⃣ Si no se encuentra nada → mostrar error
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Código no encontrado en la lista')),
    );
    Future.microtask(() => focusNodeBuscar.requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return WillPopScope(
      onWillPop: () async {
        return false;
      },
      child: BlocConsumer<TransferenciaBloc, TransferenciaState>(
        listener: (context, state) {
          debugPrint('state: $state');
          if (state is SendProductToTransferSuccess) {
            Get.snackbar(
              '360 Software Informa',
              "Se ha enviado el producto correctamente",
              backgroundColor: white,
              colorText: primaryColorApp,
              icon: Icon(Icons.error, color: Colors.green),
              isDismissible: false,
            );
          }

          if (state is SendProductToTransferFailure) {
            showScrollableErrorDialog(state.error);
          }
        },
        builder: (context, state) {
          final bloc = context.read<TransferenciaBloc>();

          return Scaffold(
            backgroundColor: white,
            body: Container(
              margin: const EdgeInsets.only(top: 5),
              width: double.infinity,
              height: size.height * 0.8,
              child: Column(
                children: [
                  //*buscador manual + lector: el campo invisible del escáner
                  // conserva el foco; tocar el buscador lo cambia a manual y
                  // el botón de código de barras reactiva el lector.
                  ClusterSearchDock(
                    controller: _searchController,
                    searchFocusNode: _searchFocusNode,
                    scannerFocusNode: focusNodeBuscar,
                    hintText: 'Escanear o buscar producto...',
                    scanner: BarcodeScannerField(
                      controller: _controllerToDo,
                      focusNode: focusNodeBuscar,
                      onBarcodeScanned: (value, context) {
                        return validateBarcode(value, context);
                      },
                    ),
                    onChanged: (value) => setState(() => _searchQuery = value),
                    onCleared: _clearSearch,
                    onActivateScanner: () => focusNodeBuscar.requestFocus(),
                  ),

                  // context.read<UserBloc>().fabricante.contains("Zebra")
                  //     ? Container(
                  //         height: 15,
                  //         margin: const EdgeInsets.only(bottom: 5),
                  //         child: TextFormField(
                  //           autofocus: true,
                  //           showCursor: false,
                  //           controller: _controllerToDo,
                  //           focusNode: focusNode1,
                  //           onChanged: (value) {
                  //             // Llamamos a la validación al cambiar el texto
                  //             validateBarcode(value, context);
                  //           },
                  //           decoration: InputDecoration(
                  //             disabledBorder: InputBorder.none,
                  //             hintStyle:
                  //                 const TextStyle(fontSize: 14, color: black),
                  //             border: InputBorder.none,
                  //           ),
                  //         ),
                  //       )
                  //     :

                  //     //*focus para leer los productos
                  //     Focus(
                  //         focusNode: focusNode1,
                  //         autofocus: true,
                  //         onKey: (FocusNode node, RawKeyEvent event) {
                  //           if (event is RawKeyDownEvent) {
                  //             if (event.logicalKey ==
                  //                 LogicalKeyboardKey.enter) {
                  //               validateBarcode(bloc.scannedValue5, context);
                  //               return KeyEventResult.handled;
                  //             } else {
                  //               // bloc.add(UpdateScannedValueEvent(
                  //               //     event.data.keyLabel, 'toDo'));
                  //               return KeyEventResult.handled;
                  //             }
                  //           }
                  //           return KeyEventResult.ignored;
                  //         },
                  //         child: Container()),

                  (_filteredProducts(bloc).isEmpty)
                      ? Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.max,
                            children: [
                              const Text('No hay productos',
                                  style: TextStyle(fontSize: 14, color: grey)),
                              const Text('Intente buscar otro producto',
                                  style: TextStyle(fontSize: 12, color: grey)),
                              Visibility(
                                visible: context
                                    .read<UserBloc>()
                                    .fabricante
                                    .contains("Zebra"),
                                child: Container(
                                  height: 60,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Expanded(
                          child: Builder(
                            builder: (context) {
                              final filtered = _filteredProducts(bloc);
                              return ListView.builder(
                                itemCount: filtered.length,
                                itemBuilder: (context, index) {
                                  final product = filtered[index];

                                  return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: GestureDetector(
                                  onTap: () {
                                    print('product: ${product.toMap()}');
                                    showDialog(
                                        context: context,
                                        builder: (context) {
                                          return const DialogLoading(
                                            message:
                                                'Cargando información del producto',
                                          );
                                        });
                                    bloc.add(LoadLocations());
                                    bloc.add(FetchPorductTransfer(
                                      product,
                                    ));

                                    Future.delayed(
                                        const Duration(milliseconds: 300), () {
                                      Navigator.pop(context);

                                      goToScreen(
                                        context,
                                        'scan-product-transfer',
                                        arguments: [product],
                                      );
                                    });
                                  },
                                  child: Card(
                                    color: product.isSelected == 1
                                        ? primaryColorAppLigth
                                        : white, // Color blanco si no está seleccionado
                                    elevation: 5,
                                    child: Padding(
                                      padding: const EdgeInsets.all(8.0),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              'Producto: ',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: primaryColorApp,
                                              ),
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              product.productName ??
                                                  'Sin nombre',
                                              style: const TextStyle(
                                                  fontSize: 12, color: black),
                                            ),
                                          ),
                                          Row(
                                            children: [
                                              Text(
                                                "Codigo: ",
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: primaryColorApp,
                                                ),
                                              ),
                                              Text(
                                                  product.productCode ??
                                                      'Sin código',
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      color: black)),
                                            ],
                                          ),
                                          Visibility(
                                            visible: product.productTracking ==
                                                'lot',
                                            child: Row(
                                              children: [
                                                Text(
                                                  "Lote: ",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: primaryColorApp,
                                                  ),
                                                ),
                                                Text(
                                                    product.lotName ??
                                                        'Sin lote',
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        color: black)),
                                                Text(
                                                    "/${product.fechaVencimiento}",
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        color: black)),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            "Ubicación de origen: ",
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: primaryColorApp,
                                            ),
                                          ),
                                          Text(
                                              product.locationName ??
                                                  'Sin ubicación',
                                              style: const TextStyle(
                                                  fontSize: 12, color: black)),
                                          Row(
                                            children: [
                                              Row(
                                                children: [
                                                  Text(
                                                    "Cantidad pendiente: ",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: primaryColorApp,
                                                    ),
                                                  ),
                                                  Text(
                                                      (product.cantidadFaltante ??
                                                              0.0)
                                                          .toString(),
                                                      style: const TextStyle(
                                                          fontSize: 12,
                                                          color: black)),
                                                ],
                                              ),
                                            ],
                                          ),
                                              Visibility(
                                            visible:
                                                product.manejaSegundaUnidad ==
                                                    1 ||
                                                product.manejaSegundaUnidad ==
                                                    true,
                                            child: Row(
                                              children: [
                                                Text(
                                                  "2nd Unidad: ",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: primaryColorApp,
                                                  ),
                                                ),
                                                Text(
                                                  "${product.uomSegundaUnidad}",
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: black,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                                },
                              );
                            },
                          ),
                        ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
