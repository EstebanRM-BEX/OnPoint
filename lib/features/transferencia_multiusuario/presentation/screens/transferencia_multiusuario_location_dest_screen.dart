import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/routes/app_router.dart';
import 'package:wms_app/features/transferencia_multiusuario/domain/entities/transferencia_claim.dart';
import 'package:wms_app/features/transferencia_multiusuario/domain/entities/transferencia_lote_producto.dart';
import 'package:wms_app/features/transferencia_multiusuario/domain/entities/transferencia_session.dart';
import 'package:wms_app/features/transferencia_multiusuario/presentation/bloc/location_dest/transferencia_multiusuario_location_dest_bloc.dart';
import 'package:wms_app/features/user/presentation/bloc/user_bloc.dart';
import 'package:wms_app/shared/utils/keyboard_watchdog.dart';
import 'package:wms_app/shared/widgets/loading_dialog_mixin.dart';
import 'package:wms_app/src/presentation/models/response_ubicaciones_model.dart';
import 'package:wms_app/src/presentation/providers/network/cubit/warning_widget_cubit.dart';

/// Réplica de RecepcionMultiusuarioLocationDestScreen para transferencia:
/// buscar/seleccionar una ubicación destino, con el mismo filtro por
/// almacén (menú "⋮" del appbar). Las ubicaciones vienen de una tabla local
/// genérica ya sincronizada (tbl_ubicaciones, UbicacionesRepository), no hay
/// endpoint nuevo.
///
/// Al seleccionar (o cancelar) vuelve a scan_product_screen.dart con
/// `Navigator.pushReplacementNamed` (esta pantalla reemplazó a esa al
/// abrirse, no hay ruta a la que hacer pop).
class TransferenciaMultiusuarioLocationDestScreen extends StatefulWidget {
  const TransferenciaMultiusuarioLocationDestScreen({
    super.key,
    required this.session,
    required this.claim,
    this.origenValidadoAt,
    this.existingLote,
  });

  final TransferenciaSession session;
  final TransferenciaClaim claim;
  // Se relaya sin cambios de vuelta a scan_product_screen.dart al volver.
  final DateTime? origenValidadoAt;
  final TransferenciaLoteProducto? existingLote;

  @override
  State<TransferenciaMultiusuarioLocationDestScreen> createState() =>
      _TransferenciaMultiusuarioLocationDestScreenState();
}

class _TransferenciaMultiusuarioLocationDestScreenState
    extends State<TransferenciaMultiusuarioLocationDestScreen>
    with WidgetsBindingObserver, LoadingDialogMixin {
  int? _selectedIndex;

  /// Versión de la búsqueda mostrada: la selección es por índice, así que se
  /// descarta cuando llega otra búsqueda o filtro.
  int? _versionVista;
  final ScrollController _scrollController = ScrollController();

  /// Pide la página siguiente al acercarse al final de la lista.
  void _onScroll() {
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      final state = context.read<TransferenciaMultiusuarioLocationDestBloc>().state;
      if (state is TransferenciaMultiusuarioLocationDestLoaded && state.hayMas) {
        context.read<TransferenciaMultiusuarioLocationDestBloc>().add(const LoadMoreTransferenciaUbicacionesDestEvent());
      }
    }
  }
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  // Watchdog: reabre el teclado si el IME del PDA (Zebra/Urovo/Chainway) lo
  // cierra solo mientras el buscador conserva el foco.
  late final KeyboardWatchdog _kbWatchdogSearch = KeyboardWatchdog(
    state: this,
    focusNode: _searchFocusNode,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    context.read<TransferenciaMultiusuarioLocationDestBloc>().add(
      const FetchTransferenciaUbicacionesDestEvent(),
    );
  }

  void _returnToScan({ResultUbicaciones? ubicacion}) {
    Navigator.pushReplacementNamed(
      context,
      AppRoutes.transferenciaMultiusuarioScanProduct,
      arguments: [
        widget.session,
        widget.claim,
        true,
        true,
        widget.origenValidadoAt,
        widget.existingLote,
        ubicacion,
      ],
    );
  }

  @override
  void didChangeMetrics() => _kbWatchdogSearch.onMetricsChanged();

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _kbWatchdogSearch.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return BlocListener<
      TransferenciaMultiusuarioLocationDestBloc,
      TransferenciaMultiusuarioLocationDestState
    >(
      listener: (context, state) {
        if (state is TransferenciaMultiusuarioLocationDestLoading) {
          showLoadingDialog('Cargando ubicaciones...');
        } else {
          hideLoadingDialog();
        }
      },
      child: Scaffold(
        backgroundColor: primaryColorApp,
        body: SafeArea(
          child: Container(
            color: white,
            width: size.width,
            height: size.height,
            child: Column(
              children: [
                _Header(onBack: _returnToScan),
                const SizedBox(height: 5),
                BlocBuilder<
                  TransferenciaMultiusuarioLocationDestBloc,
                  TransferenciaMultiusuarioLocationDestState
                >(
                  builder: (context, state) {
                    final almacen = context
                        .read<TransferenciaMultiusuarioLocationDestBloc>()
                        .selectedAlmacen;
                    return Text(
                      almacen == null || almacen.isEmpty
                          ? 'Ubicaciones de todos los almacenes'
                          : 'Ubicaciones del almacén: $almacen',
                      style: const TextStyle(
                        color: black,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Card(
                    color: white,
                    elevation: 3,
                    child: TextFormField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      style: const TextStyle(color: black, fontSize: 14),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(
                          Icons.search,
                          color: grey,
                          size: 20,
                        ),
                        suffixIcon: IconButton(
                          onPressed: () {
                            _searchController.clear();
                            context
                                .read<
                                  TransferenciaMultiusuarioLocationDestBloc
                                >()
                                .add(
                                  const SearchTransferenciaUbicacionDestEvent(
                                    '',
                                  ),
                                );
                            FocusScope.of(context).unfocus();
                          },
                          icon: const Icon(Icons.close, color: grey, size: 20),
                        ),
                        hintText: 'Buscar ubicación',
                        hintStyle: const TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                        border: InputBorder.none,
                      ),
                      onChanged: (value) {
                        context
                            .read<TransferenciaMultiusuarioLocationDestBloc>()
                            .add(SearchTransferenciaUbicacionDestEvent(value));
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child:
                      BlocBuilder<
                        TransferenciaMultiusuarioLocationDestBloc,
                        TransferenciaMultiusuarioLocationDestState
                      >(
                        builder: (context, state) {
                          if (state
                                  is TransferenciaMultiusuarioLocationDestLoading ||
                              state
                                  is TransferenciaMultiusuarioLocationDestInitial) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (state
                              is TransferenciaMultiusuarioLocationDestError) {
                            return Center(
                              child: Text(
                                state.message,
                                style: const TextStyle(
                                  color: red,
                                  fontSize: 13,
                                ),
                              ),
                            );
                          }

                          final ubicaciones =
                              state
                                  is TransferenciaMultiusuarioLocationDestLoaded
                              ? state.ubicaciones
                              : const <ResultUbicaciones>[];

                          final version = state is TransferenciaMultiusuarioLocationDestLoaded

                              ? state.version

                              : null;

                          if (version != _versionVista) {

                            _versionVista = version;

                            _selectedIndex = null;

                          }

                          final hayMas = state is TransferenciaMultiusuarioLocationDestLoaded && state.hayMas;


                          if (ubicaciones.isEmpty) {
                            return const Center(
                              child: Text(
                                'No se encontraron ubicaciones',
                                style: TextStyle(fontSize: 13, color: grey),
                              ),
                            );
                          }

                          return ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            itemCount: ubicaciones.length + (hayMas ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= ubicaciones.length) {
                                return const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Center(child: CircularProgressIndicator()),
                                );
                              }
                              final isSelected = _selectedIndex == index;
                              final ubicacion = ubicaciones[index];
                              final sinBarcode =
                                  ubicacion.barcode == null ||
                                  ubicacion.barcode == '' ||
                                  ubicacion.barcode == 'false';

                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: GestureDetector(
                                  onTap: () => setState(
                                    () => _selectedIndex = isSelected
                                        ? null
                                        : index,
                                  ),
                                  child: Card(
                                    elevation: 3,
                                    color: isSelected
                                        ? Colors.green[100]
                                        : white,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Text(
                                                'Nombre: ',
                                                style: TextStyle(
                                                  color: black,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              Text(
                                                ubicacion.name ?? '',
                                                style: TextStyle(
                                                  color: primaryColorApp,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                          Row(
                                            children: [
                                              const Text(
                                                'Barcode: ',
                                                style: TextStyle(
                                                  color: black,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                sinBarcode
                                                    ? 'Sin barcode'
                                                    : ubicacion.barcode ?? '',
                                                style: TextStyle(
                                                  color: sinBarcode
                                                      ? red
                                                      : primaryColorApp,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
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
                if (_selectedIndex != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: ElevatedButton(
                      onPressed: () {
                        // Se lee al tocar, no al construir: una página nueva
                        // de resultados pudo limpiar la selección antes del
                        // rebuild (crash `_selectedIndex!` en 1.7.7–1.7.9).
                        final idx = _selectedIndex;
                        if (idx == null) return;
                        final state = context
                            .read<TransferenciaMultiusuarioLocationDestBloc>()
                            .state;
                        if (state
                            is! TransferenciaMultiusuarioLocationDestLoaded) {
                          return;
                        }
                        if (idx >= state.ubicaciones.length) return;
                        _returnToScan(ubicacion: state.ubicaciones[idx]);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColorApp,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        minimumSize: const Size(double.infinity, 40),
                      ),
                      child: const Text(
                        'Seleccionar',
                        style: TextStyle(color: white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Header con el mismo diseño que el resto de la app (contenedor redondeado
/// abajo + WarningWidgetCubit, en vez del AppBar de Material) y el menú "⋮"
/// para filtrar por almacén.
class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 20),
      decoration: const BoxDecoration(
        color: primaryColorApp,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      width: double.infinity,
      child: Column(
        children: [
          const WarningWidgetCubit(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: white),
                onPressed: onBack,
              ),
              const Text(
                'UBICACIONES',
                style: TextStyle(color: white, fontSize: 18),
              ),
              PopupMenuButton<String?>(
                color: white,
                icon: const Icon(Icons.more_vert, color: white, size: 20),
                onSelected: (value) {
                  context.read<TransferenciaMultiusuarioLocationDestBloc>().add(
                    FilterTransferenciaUbicacionesAlmacenEvent(value),
                  );
                },
                itemBuilder: (context) {
                  final almacenes = context.read<UserBloc>().almacenes;
                  return [
                    const PopupMenuItem<String?>(
                      value: null,
                      child: Row(
                        children: [
                          Icon(
                            Icons.select_all,
                            color: primaryColorApp,
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Todos los almacenes',
                            style: TextStyle(color: black, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    ...almacenes.map(
                      (almacen) => PopupMenuItem<String?>(
                        value: almacen.name,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.file_upload_outlined,
                              color: primaryColorApp,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              almacen.name ?? '',
                              style: const TextStyle(
                                color: black,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
