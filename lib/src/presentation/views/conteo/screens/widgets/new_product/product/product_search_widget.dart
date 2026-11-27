import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/presentation/global/blocs/network/connection_status_cubit.dart';
import 'package:wms_app/src/presentation/providers/network/cubit/warning_widget_cubit.dart';
import 'package:wms_app/src/presentation/views/conteo/screens/bloc/conteo_bloc.dart';
import 'package:wms_app/src/presentation/widgets/dynamic_SearchBar_widget.dart';

class SearchProductConteoScreen extends StatefulWidget {
  const SearchProductConteoScreen({super.key});

  @override
  State<SearchProductConteoScreen> createState() => _SearchProductScreenState();
}

class _SearchProductScreenState extends State<SearchProductConteoScreen> {
  String? selectedProductKey;
  final ScrollController _productListScrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _productListScrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Primera página: los productos se consultan en SQLite, no hay lista
      // precargada.
      final bloc = context.read<ConteoBloc>();
      bloc.add(SearchProductEvent(bloc.searchControllerProducts.text));
      final route = ModalRoute.of(context);
      if (route?.animation?.isCompleted ?? true) {
        _searchFocusNode.requestFocus();
      } else {
        route!.animation!.addStatusListener(_onRouteAnimationStatus);
      }
    });
  }

  void _onRouteAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      ModalRoute.of(context)
          ?.animation
          ?.removeStatusListener(_onRouteAnimationStatus);
      if (mounted) _searchFocusNode.requestFocus();
    }
  }

  /// Pide la página siguiente al acercarse al final de la lista.
  void _onScroll() {
    final position = _productListScrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      final bloc = context.read<ConteoBloc>();
      if (bloc.hayMasProductos) bloc.add(LoadMoreProductsConteoEvent());
    }
  }

  @override
  void dispose() {
    _productListScrollController.removeListener(_onScroll);
    _searchFocusNode.dispose();
    _productListScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return BlocConsumer<ConteoBloc, ConteoState>(

      listener: (context, state) {
      },

      builder: (context, state) {
        final bloc = context.read<ConteoBloc>();

        return WillPopScope(
          onWillPop: () async => false,
          child: Scaffold(
            backgroundColor: primaryColorApp,
            body: SafeArea(
              child: Container(
                color: Colors.white,
                child: Column(
                  children: [
                    _AppBarInfo(size: size),
                    _buildSearchBar(context, bloc, size),
                    Expanded(child: _buildProductList(context, bloc)),
                    const SizedBox(height: 20),
                    _buildSelectButton(bloc, size),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchBar(BuildContext context, ConteoBloc bloc, Size size) {
    return DynamicSearchBar(
      controller: bloc.searchControllerProducts,
      focusNode: _searchFocusNode,
      hintText: "Buscar producto",
      onSearchChanged: (value) {
        bloc.add(SearchProductEvent(value));
      },
      onSearchCleared: () {
        bloc.add(SearchProductEvent(''));
        _searchFocusNode.requestFocus();
      },
      onTap: () {},
    );
  }

  Widget _buildProductList(BuildContext context, ConteoBloc bloc) {
    // Ya vienen ordenados de SQLite: ubicación actual, luego ubicación 0 y
    // el resto.
    final productos = bloc.productosFiltersSearch;

    if (productos.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('No se encontraron productos',
                style: TextStyle(fontSize: 14, color: grey)),
            Text('Prueba con otro término de búsqueda',
                style: TextStyle(fontSize: 12, color: grey)),
          ],
        ),
      );
    }

    return Scrollbar(
      controller: _productListScrollController,
      thumbVisibility: true,
      child: ListView.builder(
        controller: _productListScrollController,
        itemCount: productos.length + (bloc.hayMasProductos ? 1 : 0),
        // Perezoso: solo se arman las tarjetas visibles. Antes se armaba una
        // por producto en cada setState (al tocar uno), y eso congelaba la UI.
        itemBuilder: (context, index) => index < productos.length
            ? _buildProductCard(
                context,
                bloc,
                productos[index],
                productos[index].productId,
                productos[index].lotId,
              )
            : const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
      ),
    );
  }

  Widget _buildProductCard(BuildContext context, ConteoBloc bloc,
      dynamic product, dynamic productId, dynamic lotId) {
    final currentKey = '${productId}_$lotId';
    final isSelected = selectedProductKey == currentKey;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: GestureDetector(
        onTap: () {
          debugPrint("Selected product: ${product.toMap()}");
          setState(() => selectedProductKey = isSelected ? null : currentKey);
        },
        child: Card(
          elevation: 3,
          color: isSelected
              ? Colors.green[100]
              : product.locationId == bloc.currentUbication?.id
                  ? Colors.grey[300]
                  : white,
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow("Nombre:", product.name, highlight: true),
                _buildInfoRow("Categoria:", product.category,
                    emptyText: 'Sin categoría'),
                _buildInfoRow("Barcode:", product.barcode,
                    emptyText: 'Sin barcode'),
                _buildInfoRow("Code:", product.code,
                    emptyText: 'Sin código de producto'),
                _buildInfoRow("UND:", product.uom, emptyText: 'Sin unidad'),
                // _buildInfoRow("Ubicación:", product.locationName,
                //     emptyText: 'Sin ubicación'),
                _buildInfoRow("Lote:", product.lotName, emptyText: 'Sin lote'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value,
      {String emptyText = '', bool highlight = false}) {
    final isEmpty = value == null || value.isEmpty || value == false;
    return Row(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: black)),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            isEmpty ? emptyText : value,
            style: TextStyle(
              fontSize: 12,
              color: isEmpty ? red : (highlight ? primaryColorApp : black),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectButton(ConteoBloc bloc, Size size) {
    return Visibility(
      visible: selectedProductKey != null,
      child: ElevatedButton(
        onPressed: () {
          if (selectedProductKey == null) return;

          final parts = selectedProductKey!.split('_');
          final selectedProductId = int.parse(parts[0]);
          final selectedLotId = int.parse(parts[1]);

          final selectedProduct = bloc.productosFiltersSearch.firstWhere(
            (p) => p.productId == selectedProductId && p.lotId == selectedLotId,
          );

          FocusScope.of(context).unfocus();

          bloc.add(ValidateFieldsEvent(field: "product", isOk: true));
          bloc.add(
              ChangeProductIsOkEvent(true, selectedProduct, 0, true, 0, 0, 0));

          setState(() => selectedProductKey = null);

          Navigator.pushReplacementNamed(
            context,
            'new-product-conteo',
          );

          Get.snackbar(
            'Producto Seleccionado',
            'Has seleccionado el producto: ${selectedProduct.name}',
            backgroundColor: white,
            colorText: primaryColorApp,
            icon: const Icon(Icons.check, color: Colors.green),
            isDismissible: false,
          );
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColorApp,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          minimumSize: Size(size.width * 0.9, 40),
        ),
        child: const Text("Seleccionar", style: TextStyle(color: white)),
      ),
    );
  }
}

class _AppBarInfo extends StatelessWidget {
  const _AppBarInfo({required this.size});
  final Size size;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConnectionStatusCubit, ConnectionStatus>(
      builder: (context, connectionStatus) {
        return Container(
          decoration: BoxDecoration(
            color: primaryColorApp,
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(20),
            ),
          ),
          width: double.infinity,
          child: BlocBuilder<ConteoBloc, ConteoState>(
            builder: (context, state) {
              return Column(
                children: [
                  const WarningWidgetCubit(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: white),
                        onPressed: () {
                          final bloc = context.read<ConteoBloc>();
                          bloc.searchControllerProducts.clear();
                          bloc.add(SearchProductEvent(''));
                          Navigator.pushReplacementNamed(
                            context,
                            'new-product-conteo',
                          );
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
              );
            },
          ),
        );
      },
    );
  }
}