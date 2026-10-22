import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/presentation/global/blocs/network/connection_status_cubit.dart';
import 'package:wms_app/src/presentation/providers/network/cubit/warning_widget_cubit.dart';
import 'package:wms_app/features/print_labels/presentation/bloc/print_labels_bloc.dart';
import 'package:wms_app/features/print_labels/data/models/product_label.dart';
import 'package:wms_app/src/presentation/widgets/dynamic_SearchBar_widget.dart';
import 'package:wms_app/features/printing/presentation/widgets/modal_printers_list.dart';

class PrintLabelsProductsScreen extends StatefulWidget {
  const PrintLabelsProductsScreen({super.key});

  @override
  State<PrintLabelsProductsScreen> createState() =>
      _PrintLabelsProductsScreenState();
}

class _PrintLabelsProductsScreenState extends State<PrintLabelsProductsScreen> {
  // Debounce del buscador: evita filtrar toda la lista en cada tecla; solo
  // dispara la búsqueda 200ms después de la última pulsación.
  Timer? _searchDebounce;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// Pide la página siguiente al acercarse al final de la lista.
  void _onScroll() {
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      final bloc = context.read<PrintLabelsBloc>();
      if (bloc.hayMasProductos) bloc.add(LoadMoreProductsEvent());
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return BlocConsumer<PrintLabelsBloc, PrintLabelsState>(
      listener: (context, state) {},
      builder: (context, state) {
        final bloc = context.read<PrintLabelsBloc>();

        return WillPopScope(
          onWillPop: () async => false,
          child: Scaffold(
            backgroundColor: primaryColorApp,
            body: SafeArea(
              child: Container(
                color: white,
                child: Column(
                  children: [
                    _AppBarInfo(size: size),
                    DynamicSearchBar(
                      controller: bloc.searchControllerProducts,
                      hintText: "Buscar producto",
                      onSearchChanged: (value) {
                        _searchDebounce?.cancel();
                        _searchDebounce = Timer(
                          const Duration(milliseconds: 200),
                          () {
                            if (mounted) bloc.add(SearchProductEvent(value));
                          },
                        );
                      },
                      onSearchCleared: () {
                        // Cancelamos cualquier búsqueda pendiente para que no
                        // pise el "limpiar".
                        _searchDebounce?.cancel();
                        bloc.searchControllerProducts.clear();
                        bloc.add(SearchProductEvent(''));
                        Future.microtask(() {
                          if (mounted) {
                            FocusScope.of(context).unfocus();
                          }
                        });
                      },
                      onTap: () {},
                    ),
                    Expanded(
                      child: bloc.productosFilters.isEmpty
                          ? const _NoProductsMessage()
                          : Builder(
                              builder: (_) {
                                // Los seleccionados (de las páginas cargadas)
                                // van primero; el resto conserva su orden.
                                final selected = bloc.selectedProducts;
                                final ordered = <ProductLabel>[
                                  ...bloc.productosFilters.where(
                                      (p) => selected.containsKey(p.productId)),
                                  ...bloc.productosFilters.where(
                                      (p) => !selected.containsKey(p.productId)),
                                ];
                                return ListView.builder(
                                  controller: _scrollController,
                                  itemCount: ordered.length +
                                      (bloc.hayMasProductos ? 1 : 0),
                                  itemBuilder: (_, index) {
                                    if (index >= ordered.length) {
                                      return const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      );
                                    }
                                    final product = ordered[index];
                                    final alreadyAdded = selected
                                        .containsKey(product.productId);
                                    return ProductListTile(
                                  product: product,
                                  isAdded: alreadyAdded,
                                  // cantidad de etiquetas a imprimir del producto
                                  quantity: selected[product.productId] ?? 0,
                                  onAddRemove: () {
                                    if (alreadyAdded) {
                                      bloc.add(
                                        RemoveSelectedProductEvent(
                                          product.productId,
                                        ),
                                      );
                                    } else {
                                      bloc.add(
                                        AddSelectedProductEvent(
                                          product.productId,
                                        ),
                                      );
                                    }
                                  },
                                  onIncrement: () => bloc.add(
                                    IncrementProductQtyEvent(product.productId),
                                  ),
                                  onDecrement: () => bloc.add(
                                    DecrementProductQtyEvent(product.productId),
                                  ),
                                );
                                  },
                                );
                              },
                            ),
                    ),
                    if (bloc.selectedProducts.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Badge(
                          // Contador tipo notificación con el número de
                          // productos distintos seleccionados.
                          label: Text('${bloc.selectedProducts.length}'),
                          backgroundColor: Colors.red,
                          largeSize: 20,
                          offset: const Offset(-8, 2),
                          child: ElevatedButton(
                            onPressed: () {
                              FocusScope.of(context).unfocus();
                              ModalPrintersList.show(
                                context,
                                // ids expandidos según la cantidad de cada uno
                                resIds: bloc.expandedResIds,
                                companyId: 1,
                                modulo: 'product.product',
                                onPrintSuccess: () =>
                                    bloc.add(ClearSelectedProductsEvent()),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColorApp,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              minimumSize: Size(size.width * 0.9, 40),
                            ),
                            child: const Text(
                              "Imprimir Etiqueta",
                              style: TextStyle(color: white),
                            ),
                          ),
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
  }
}

class ProductListTile extends StatelessWidget {
  const ProductListTile({
    super.key,
    required this.product,
    required this.isAdded,
    required this.onAddRemove,
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
  });

  final ProductLabel product;
  final bool isAdded;
  final VoidCallback onAddRemove;

  /// Cantidad de etiquetas a imprimir de este producto (0 si no está seleccionado).
  final int quantity;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    // Sin BlocBuilder por item: los datos llegan por parámetro, así que solo se
    // reconstruye cuando el ListView.builder padre lo pide (no todos los tiles
    // en cada cambio de estado del bloc).
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: GestureDetector(
        // Si ya está seleccionado, el toque en la tarjeta no lo quita: se
        // gestiona con el stepper (bajar de 1 lo deselecciona).
        onTap: isAdded ? null : onAddRemove,
        child: Card(
          elevation: 3,
          color: isAdded ? Colors.green[100] : white,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildProductRow('Nombre', product.name, isError: false),
                      _buildProductRow(
                        'Barcode',
                        product.barcode,
                        isError: product.barcode.isEmpty,
                      ),
                      _buildProductRow(
                        'Code',
                        product.code,
                        isError: product.code.isEmpty,
                      ),
                    ],
                  ),
                ),
                if (isAdded)
                  // Stepper de cantidad de etiquetas del producto.
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        visualDensity: VisualDensity.compact,
                        onPressed: onDecrement,
                        icon: const Icon(Icons.remove_circle_outline,
                            color: primaryColorApp, size: 26),
                      ),
                      Container(
                        width: 30,
                        alignment: Alignment.center,
                        child: Text(
                          '$quantity',
                          style: const TextStyle(
                            color: primaryColorApp,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        visualDensity: VisualDensity.compact,
                        onPressed: onIncrement,
                        icon: const Icon(Icons.add_circle,
                            color: primaryColorApp, size: 26),
                      ),
                    ],
                  )
                else
                  const Icon(
                    Icons.add_circle_outline,
                    color: primaryColorApp,
                    size: 24,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductRow(String label, String value, {bool isError = false}) {
    final displayValue =
        value.isEmpty ? 'Sin ${label.toLowerCase()}' : value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text('$label: ', style: const TextStyle(color: black, fontSize: 12)),
          Expanded(
            child: Text(
              displayValue,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isError ? red : primaryColorApp,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppBarInfo extends StatelessWidget {
  const _AppBarInfo({required this.size});

  final Size size;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: primaryColorApp,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      width: double.infinity,
      child: BlocBuilder<ConnectionStatusCubit, ConnectionStatus>(
        builder: (context, status) => Column(
          children: [
            const WarningWidgetCubit(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: white),
                  onPressed: () {
                    final bloc = context.read<PrintLabelsBloc>();
                    bloc.searchControllerProducts.clear();
                    Navigator.pushReplacementNamed(context, 'print-labels',
                        arguments: [bloc]);
                  },
                ),
                Padding(
                  padding: EdgeInsets.only(left: size.width * 0.22),
                  child: const Text(
                    'PRODUCTOS',
                    style: TextStyle(color: white, fontSize: 18),
                  ),
                ),
                const Spacer(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NoProductsMessage extends StatelessWidget {
  const _NoProductsMessage();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: const [
        Text('No hay productos', style: TextStyle(fontSize: 14, color: grey)),
        Text(
          'No tiene productos en la base de datos',
          style: TextStyle(fontSize: 12, color: grey),
        ),
        SizedBox(height: 60),
      ],
    );
  }
}
