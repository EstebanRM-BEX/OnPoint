import 'dart:ui';
import 'package:wms_app/core/interfaces/i_vibration_service.dart';
import 'package:wms_app/core/interfaces/i_audio_service.dart';
import 'package:wms_app/injection_container.dart';
// ignore_for_file: use_super_parameters, unrelated_type_equality_checks, use_build_context_synchronously

import 'package:wms_app/shared/widgets/wms_headers_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/presentation/global/blocs/network/connection_status_cubit.dart';
import 'package:wms_app/src/presentation/providers/network/cubit/warning_widget_cubit.dart';
import 'package:wms_app/features/user/presentation/bloc/user_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_packing/models/packing_response_model.dart';
import 'package:wms_app/src/presentation/views/wms_packing/presentation/packing-batch/screens/widgets/orden_secuencia_pedidos_menu.dart';
import 'package:wms_app/src/presentation/views/wms_packing/presentation/packing-batch/bloc/wms_packing_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_packing/widgets/packing_origins_dialog.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/dialog_loadingPorduct_widget.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/progressIndicatos_widget.dart';
import 'package:wms_app/shared/widgets/barcode_scanner_widget.dart';
import 'package:wms_app/src/presentation/widgets/dynamic_SearchBar_widget.dart';

class PakingListScreen extends StatefulWidget {
  const PakingListScreen({Key? key, required this.batchModel})
      : super(key: key);

  final BatchPackingModel? batchModel;

  @override
  State<PakingListScreen> createState() => _PakingListScreenState();
}

bool isSearch = false;

class _PakingListScreenState extends State<PakingListScreen>
    with WidgetsBindingObserver {
  FocusNode focusNodeBuscar = FocusNode();
  final TextEditingController _controllerToDo = TextEditingController();
  final IAudioService _audioService = getIt<IAudioService>();
  final IVibrationService _vibrationService = getIt<IVibrationService>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void validateBarcode(String value, BuildContext context) {
    final bloc = context.read<WmsPackingBloc>();
    final scan = (bloc.scannedValue5.isEmpty ? value : bloc.scannedValue5)
        .trim()
        .toLowerCase();

    _controllerToDo.clear();
    debugPrint('🔎 Scan barcode (batch picking): $scan');

    // 1. Obtener la lista original del BLoC (es una referencia)
    final List<dynamic> rawPedidos = bloc.listOfPedidosFilters;
// 2. Crear una copia modificable de la lista original
    final List<dynamic> sortedListOfPedidos = List.from(rawPedidos);
// 3. Aplicar el ordenamiento
// La lógica: Los pedidos con isTerminate != 1 (o sea, 0 o null) deben ir primero.
// El comparador hará que 0 vaya antes que 1.
    sortedListOfPedidos.sort((a, b) {
      // Converte a.isTerminate a un entero (0 si es null/0, 1 si es 1)
      final aTerminate = a.isTerminate == 1 ? 1 : 0;
      // Converte b.isTerminate a un entero (0 si es null/0, 1 si es 1)
      final bTerminate = b.isTerminate == 1 ? 1 : 0;
      // Compara: 0 (Pendiente/No Terminado) < 1 (Terminado)
      return aTerminate.compareTo(bTerminate);
    });

// ✅ 4. La variable final a usar es la lista ordenada
    final listOfPedidos = sortedListOfPedidos;

    void processBatch(PedidoPacking pedido) {
      Future.microtask(() => focusNodeBuscar.requestFocus());
      try {
        _handlePedidoTap(context, pedido, context);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error al cargar los datos'),
            duration: Duration(seconds: 4),
          ),
        );
      }
    }

    // Buscar el producto usando el código de barras principal o el código de producto
    final batchs = listOfPedidos.firstWhere(
      (b) =>
          b.name?.toLowerCase() == scan || b.zonaEntrega?.toLowerCase() == scan,
      orElse: () => PedidoPacking(),
    );

    if (batchs.id != null) {
      debugPrint(
          '🔎 pedido encontrado : ${batchs.id} ${batchs.name} - ${batchs.zonaEntrega}');
      processBatch(batchs);
      return;
    } else {
      _audioService.playErrorSound();
      _vibrationService.vibrate();
      Future.microtask(() => focusNodeBuscar.requestFocus());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pedido no encontrado en la lista')),
      );
    }
  }

  bool _isSecuenciaIncorrecta(WmsPackingBloc bloc, PedidoPacking pedido) {
    if (pedido.isTerminate == 1) return false;

    // Obtenemos todos los pedidos pendientes del batch
    final pendingPedidos =
        bloc.listOfPedidos.where((p) => p.isTerminate != 1).toList();

    // Verificamos si al menos un pedido pendiente tiene secuencia WMS asignada
    final anyHasSecuencia = pendingPedidos.any((p) {
      final sec = bloc.originDePedido(p)?.secuenciaWms?.trim() ?? '';
      return sec.isNotEmpty;
    });

    // Si ningún pedido pendiente tiene secuencia, se omite la validación
    if (!anyHasSecuencia) return false;

    final pedidoSec = bloc.originDePedido(pedido)?.secuenciaWms?.trim() ?? '';

    // Si este pedido no tiene secuencia pero hay otros pendientes que sí tienen,
    // el que no tiene secuencia debe realizarse de último -> advertencia
    if (pedidoSec.isEmpty) return true;

    final ascendente = bloc.secuenciaAscendente;

    int compareSec(String a, String b) {
      final nA = num.tryParse(a);
      final nB = num.tryParse(b);
      if (nA != null && nB != null) {
        return nA.compareTo(nB);
      }
      return a.compareTo(b);
    }

    // Comparamos contra todos los demás pedidos pendientes que tengan secuencia
    for (final p in pendingPedidos) {
      if (p.id == pedido.id) continue;
      final pSec = bloc.originDePedido(p)?.secuenciaWms?.trim() ?? '';
      if (pSec.isEmpty) continue;

      final cmp = compareSec(pSec, pedidoSec);
      if (ascendente) {
        // En orden ascendente (menor primero), si existe un pedido pendiente con secuencia menor -> advertencia
        if (cmp < 0) return true;
      } else {
        // En orden descendente (mayor primero), si existe un pedido pendiente con secuencia mayor -> advertencia
        if (cmp > 0) return true;
      }
    }

    return false;
  }

  void _showSecuenciaIncorrectaDialog(
      BuildContext context, PedidoPacking pedido) {
    _audioService.playErrorSound();
    _vibrationService.vibrate();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            title: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: Colors.orange, size: 28),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Secuencia de carga incorrecta',
                    style: TextStyle(
                      color: primaryColorApp,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: const Text(
              'Está seleccionando un pedido que no corresponde al orden de la secuencia de carga. ¿Desea continuar?',
              style: TextStyle(fontSize: 14, color: black),
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogCtx).pop();
                  Future.microtask(() => focusNodeBuscar.requestFocus());
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: grey,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Cancelar',
                  style: TextStyle(color: white),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogCtx).pop();
                  _navigateToPedido(context, pedido);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColorApp,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Seguir',
                  style: TextStyle(color: white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _handlePedidoTap(BuildContext context, PedidoPacking pedido,
      BuildContext contextBuilder) {
    final packingBloc = context.read<WmsPackingBloc>();

    if (_isSecuenciaIncorrecta(packingBloc, pedido)) {
      _showSecuenciaIncorrectaDialog(context, pedido);
      return;
    }

    _navigateToPedido(context, pedido);
  }

  void _navigateToPedido(BuildContext context, PedidoPacking pedido) async {
    final packingBloc = context.read<WmsPackingBloc>();

    packingBloc.add(ShowDetailvent(true));
    packingBloc.packages = [];
    packingBloc.add(LoadAllProductsFromPedidoEvent(
      pedido.id ?? 0,
    ));

    // Variable para almacenar el contexto del diálogo
    BuildContext? dialogContext;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        // ✅ Capturamos el contexto del diálogo (ctx)
        dialogContext = ctx; // Almacenamos la referencia
        return const DialogLoading(
          message: 'Cargando interfaz...',
        );
      },
    );

    await Future.delayed(const Duration(seconds: 1));

    // ✅ CORRECCIÓN CRÍTICA: Usar el contexto del diálogo si está disponible
    if (dialogContext != null && mounted) {
      Navigator.of(dialogContext!, rootNavigator: true).pop();
    }

    // Aseguramos que el teclado esté cerrado antes de navegar
    FocusScope.of(context).unfocus();

    // Viajamos a la vista de detalle de un pedido
    Navigator.pushReplacementNamed(context, 'packing-detail',
        arguments: [pedido, widget.batchModel, 0]);
    debugPrint('Pedido seleccionado: ${pedido.toMap()}');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return WillPopScope(
      onWillPop: () async {
        return false;
      },
      child: BlocConsumer<WmsPackingBloc, WmsPackingState>(
        listener: (context, state) {},
        builder: (context, state) {
          return Scaffold(
            backgroundColor: primaryColorApp,
            body: BlocBuilder<WmsPackingBloc, WmsPackingState>(
              builder: (context, state) {
                return SafeArea(
                  child: Container(
                    color: white,
                    width: size.width * 1,
                    height: size.height * 1,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          //appbar
                          Container(
                            decoration: BoxDecoration(
                              color: primaryColorApp,
                              borderRadius: const BorderRadius.only(
                                bottomLeft: Radius.circular(20),
                                bottomRight: Radius.circular(20),
                              ),
                            ),
                            width: double.infinity,
                            child: BlocBuilder<ConnectionStatusCubit,
                                ConnectionStatus>(builder: (context, status) {
                              return Column(
                                children: [
                                  const WarningWidgetCubit(),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.arrow_back,
                                            color: white),
                                        onPressed: () {
                                          if (state
                                              is BatchsPackingLoadingState) {
                                            return;
                                          }
                                          context.read<WmsPackingBloc>().add(
                                              LoadBatchPackingFromDBEvent());

                                          context
                                              .read<WmsPackingBloc>()
                                              .searchControllerPedido
                                              .clear();
                                          Navigator.pushReplacementNamed(
                                            context,
                                            'wms-packing',
                                          );
                                        },
                                      ),
                                      Padding(
                                        padding: EdgeInsets.only(
                                            left: size.width * 0.27),
                                        child: const Text("PACKING",
                                            style: TextStyle(
                                                color: white, fontSize: 18)),
                                      ),
                                      const Spacer(),
                                      OrdenSecuenciaPedidosMenu(
                                        ascendente: context
                                            .read<WmsPackingBloc>()
                                            .secuenciaAscendente,
                                        onOrden: (asc) => context
                                            .read<WmsPackingBloc>()
                                            .add(
                                                OrdenarPedidosPorSecuenciaEvent(
                                                    asc)),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            }),
                          ),

                          SizedBox(
                            width: size.width,
                            child: SingleChildScrollView(
                              child: Column(
                                children: [
                                  //*card informativa
                                  Visibility(
                                    visible: !context
                                            .read<WmsPackingBloc>()
                                            .isKeyboardVisible &&
                                        context
                                            .read<WmsPackingBloc>()
                                            .searchControllerPedido
                                            .text
                                            .isEmpty,
                                    child: Card(
                                      elevation: 5,
                                      color: Colors.grey[200],
                                      child: Container(
                                        padding: const EdgeInsets.only(
                                            left: 10, right: 10, bottom: 10),
                                        margin: const EdgeInsets.only(top: 10),
                                        width: size.width * 0.9,
                                        child: Column(
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Align(
                                                      alignment: Alignment.centerLeft,
                                                      child: Text(
                                                        widget.batchModel?.name ?? '',
                                                        style: TextStyle(
                                                            fontSize: 16,
                                                            color: primaryColorApp,
                                                            fontWeight:
                                                                FontWeight.bold),
                                                      )),
                                                ),
                                                if ((widget.batchModel?.origin ?? []).isNotEmpty)
                                                  GestureDetector(
                                                    onTap: () => PackingOriginsDialog.show(
                                                      context,
                                                      batchName: widget.batchModel?.name ?? '',
                                                      origins: widget.batchModel?.origin ?? [],
                                                    ),
                                                    child: Icon(
                                                      Icons.local_shipping,
                                                      color: primaryColorApp,
                                                      size: 20,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            WmsHeadersInline(
                                                  secuencia: context
                                                      .read<WmsPackingBloc>()
                                                      .secuencia,
                                                  placa: context
                                                      .read<WmsPackingBloc>()
                                                      .placa,
                                                  labelColor: primaryColorApp,
                                                ),
                                            Row(
                                              children: [
                                                const Align(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Text(
                                                      'Responsable: ',
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          color: black),
                                                    )),
                                                Align(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Text(
                                                      widget.batchModel
                                                                      ?.userName ==
                                                                  false ||
                                                              widget.batchModel
                                                                      ?.userName ==
                                                                  ""
                                                          ? 'Sin responsable'
                                                          : "${widget.batchModel?.userName}",
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          color:
                                                              primaryColorApp),
                                                    )),
                                              ],
                                            ),
                                            const Align(
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                  "Tipo de operación: ",
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      color: black),
                                                )),
                                            SizedBox(
                                              width: size.width * 0.9,
                                              child: Text(
                                                widget.batchModel
                                                            ?.pickingTypeId ==
                                                        false
                                                    ? 'Sin tipo de operación'
                                                    : "${widget.batchModel?.pickingTypeId}",
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: primaryColorApp),
                                              ),
                                            ),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.start,
                                              children: [
                                                const Align(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Text(
                                                      "Fecha programada:",
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          color: black),
                                                    )),
                                                const SizedBox(width: 10),
                                                Builder(
                                                  builder: (context) {
                                                    // Verifica si `scheduledDate` es false o null
                                                    String displayDate;
                                                    if (widget.batchModel
                                                                ?.scheduleddate ==
                                                            false ||
                                                        widget.batchModel
                                                                ?.scheduleddate ==
                                                            null) {
                                                      displayDate = 'sin fecha';
                                                    } else {
                                                      try {
                                                        DateTime dateTime =
                                                            DateTime.parse(widget
                                                                    .batchModel
                                                                    ?.scheduleddate
                                                                    .toString() ??
                                                                ""); // Parsear la fecha
                                                        // Formatear la fecha usando Intl
                                                        displayDate = DateFormat(
                                                                'dd MMMM yyyy',
                                                                'es_ES')
                                                            .format(dateTime);
                                                      } catch (e) {
                                                        displayDate =
                                                            'sin fecha'; // Si ocurre un error al parsear
                                                      }
                                                    }

                                                    return Container(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Text(
                                                        displayDate,
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                            fontSize: 12,
                                                            color:
                                                                primaryColorApp),
                                                        textAlign:
                                                            TextAlign.center,
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 5),
                                            Card(
                                              elevation: 3,
                                              color: primaryColorApp,
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                    left: 10,
                                                    right: 10,
                                                    top: 10,
                                                    bottom: 5),
                                                child: ProgressIndicatorWidget(
                                                  progress: context
                                                          .read<
                                                              WmsPackingBloc>()
                                                          .listOfPedidos
                                                          .isNotEmpty
                                                      ? context
                                                              .read<
                                                                  WmsPackingBloc>()
                                                              .listOfPedidos
                                                              .where((element) =>
                                                                  element
                                                                      .isTerminate ==
                                                                  1)
                                                              .length /
                                                          context
                                                              .read<
                                                                  WmsPackingBloc>()
                                                              .listOfPedidos
                                                              .length
                                                      : 0.0,
                                                  completed: context
                                                      .read<WmsPackingBloc>()
                                                      .listOfPedidos
                                                      .where((element) =>
                                                          element.isTerminate ==
                                                          1)
                                                      .length,
                                                  total: context
                                                      .read<WmsPackingBloc>()
                                                      .listOfPedidos
                                                      .length,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  //*barra de buscar
                                  DynamicSearchBar(
                                    // 1. CONTROLADOR Y FOCO
                                    controller: context
                                        .read<WmsPackingBloc>()
                                        .searchControllerPedido,
                                    hintText: "Buscar pedido o placa",

                                    // 2. LÓGICA DE BÚSQUEDA (onChanged)
                                    onSearchChanged: (value) {
                                      // Integra directamente la lógica del BLoC para buscar pedidos
                                      context.read<WmsPackingBloc>().add(
                                          SearchPedidoPackingEvent(value,
                                              widget.batchModel?.id ?? 0));
                                    },

                                    // 3. LÓGICA DE LIMPIEZA (onSearchCleared)
                                    onSearchCleared: () {
                                      final packingBloc =
                                          context.read<WmsPackingBloc>();

                                      // 3.1 Disparar evento de búsqueda vacía
                                      packingBloc.add(SearchPedidoPackingEvent(
                                          '', widget.batchModel?.id ?? 0));

                                      // 3.2 Apagar el teclado y limpiar

                                      // 3.3 Restaurar el foco (con chequeo de seguridad asíncrono)
                                      Future.delayed(
                                          const Duration(milliseconds: 100),
                                          () {
                                        if (mounted) {
                                          // Usamos mounted si estamos en un StatefulWidget
                                          FocusScope.of(context)
                                              .requestFocus(focusNodeBuscar);
                                        }
                                      });
                                    },

                                    // 4. LÓGICA DE ACTIVACIÓN DEL TECLADO (onTap)

                                    // 5. Propiedades específicas del diseño (ajustadas al DynamicSearchBar)
                                  ),
                                  //*buscar por scan

                                  BarcodeScannerField(
                                    controller: _controllerToDo,
                                    focusNode: focusNodeBuscar,
                                    onBarcodeScanned: (value, context) {
                                      return validateBarcode(value, context);
                                    },
                                  ),

                                  //*listado de pedidos
                                  BlocBuilder<WmsPackingBloc, WmsPackingState>(
                                    builder: (context, state) {
                                      final packingBloc =
                                          context.read<WmsPackingBloc>();

                                      // Pendientes, en el orden del bloc
                                      // (secuencia WMS → order_tms).
                                      final sortedPedidos = packingBloc
                                          .listOfPedidosFilters
                                          .where((p) => p.isTerminate == 0)
                                          .toList();

                                      return Container(
                                        width: size.width * 1,
                                        height: size.height * 0.46,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: (packingBloc.listOfPedidosFilters
                                                .where((batch) =>
                                                    batch.isTerminate == 0)
                                                .isEmpty)
                                            ? Center(
                                                // Reemplazamos Expanded por Center
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    const Text('No hay pedidos',
                                                        style: TextStyle(
                                                            fontSize: 14,
                                                            color: grey)),
                                                    const Text(
                                                        'Intente buscar otro producto',
                                                        style: TextStyle(
                                                            fontSize: 12,
                                                            color: grey)),
                                                    if (context
                                                        .read<UserBloc>()
                                                        .fabricante
                                                        .contains("Zebra"))
                                                      const SizedBox(
                                                          height: 60),
                                                  ],
                                                ),
                                              )
                                            : ListView.builder(
                                                itemCount:
                                                    sortedPedidos.length,
                                                itemBuilder: (context, index) {
                                                  final PedidoPacking packing =
                                                      sortedPedidos[index];
                                                  final origin = packingBloc
                                                      .originDePedido(packing);

                                                  return GestureDetector(
                                                    onTap: () {
                                                      _handlePedidoTap(context,
                                                          packing, context);
                                                    },
                                                    child: Card(
                                                      elevation: 5,
                                                      color: packing
                                                                  .isTerminate ==
                                                              1
                                                          ? Colors.green[100]
                                                          : packing.isSelected ==
                                                                  1
                                                              ? primaryColorAppLigth
                                                              : Colors.white,
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                horizontal: 15,
                                                                vertical: 15),
                                                        child: Column(
                                                          children: [
                                                            Row(
                                                              children: [
                                                                Text("Nombre:",
                                                                    style: TextStyle(
                                                                        fontSize:
                                                                            12,
                                                                        color:
                                                                            primaryColorApp)),
                                                                const SizedBox(
                                                                    width: 10),
                                                                Flexible(
                                                                  child: Text(
                                                                      packing.name ??
                                                                          " ",
                                                                      style: const TextStyle(
                                                                          fontSize:
                                                                              12,
                                                                          color:
                                                                              black)),
                                                                ),
                                                              ],
                                                            ),
                                                            Row(
                                                              children: [
                                                                Text("Zona:",
                                                                    style: TextStyle(
                                                                        fontSize:
                                                                            12,
                                                                        color:
                                                                            primaryColorApp)),
                                                                const SizedBox(
                                                                    width: 10),
                                                                Flexible(
                                                                  child: Text(
                                                                      packing.zonaEntrega ??
                                                                          "",
                                                                      style: const TextStyle(
                                                                          fontSize:
                                                                              12,
                                                                          color:
                                                                              black)),
                                                                ),
                                                              ],
                                                            ),
                                                            WmsHeadersInline(
                                                              secuencia: origin
                                                                      ?.secuenciaWms ??
                                                                  packingBloc
                                                                      .secuencia,
                                                              placa: origin
                                                                      ?.placaWms ??
                                                                  packingBloc
                                                                      .placa,
                                                              consolidado: origin
                                                                      ?.consolidadoWms ??
                                                                  '',
                                                              labelColor:
                                                                  primaryColorApp,
                                                            ),
                                                            Row(
                                                              children: [
                                                                Text(
                                                                    "Zona TMS:",
                                                                    style: TextStyle(
                                                                        fontSize:
                                                                            12,
                                                                        color:
                                                                            primaryColorApp)),
                                                                const SizedBox(
                                                                    width: 10),
                                                                Flexible(
                                                                  child: Text(
                                                                      packing.zonaEntregaTms ??
                                                                          " ",
                                                                      style: const TextStyle(
                                                                          fontSize:
                                                                              12,
                                                                          color:
                                                                              black)),
                                                                ),
                                                              ],
                                                            ),
                                                            Row(
                                                              children: [
                                                                Text(
                                                                    "Cantidad de productos:",
                                                                    style: TextStyle(
                                                                        fontSize:
                                                                            12,
                                                                        color:
                                                                            primaryColorApp)),
                                                                const SizedBox(
                                                                    width: 10),
                                                                Expanded(
                                                                  child: Text(
                                                                      packing
                                                                          .cantidadProductos
                                                                          .toString(),
                                                                      style: const TextStyle(
                                                                          fontSize:
                                                                              12,
                                                                          color:
                                                                              black)),
                                                                ),
                                                                Container(
                                                                  margin:
                                                                      const EdgeInsets
                                                                          .only(
                                                                          left:
                                                                              10),
                                                                  width: 85,
                                                                  height: 20,
                                                                  decoration: BoxDecoration(
                                                                      color: packing.isTerminate == 1
                                                                          ? primaryColorAppLigth
                                                                          : packing.isSelected != 1
                                                                              ? grey
                                                                              : Colors.green[100],
                                                                      borderRadius: BorderRadius.circular(10)),
                                                                  child: Center(
                                                                    child: Text(
                                                                      packing.isTerminate ==
                                                                              1
                                                                          ? 'Terminado'
                                                                          : packing.isSelected != 1
                                                                              ? 'Sin procesar'
                                                                              : 'En proceso',
                                                                      style: TextStyle(
                                                                          color: packing.isTerminate == 1
                                                                              ? black
                                                                              : packing.isSelected != 1
                                                                                  ? white
                                                                                  : black,
                                                                          fontSize: 12),
                                                                      textAlign:
                                                                          TextAlign
                                                                              .center,
                                                                    ),
                                                                  ),
                                                                )
                                                              ],
                                                            ),
                                                            Row(
                                                              children: [
                                                                Text(
                                                                    'Referencia:',
                                                                    style: TextStyle(
                                                                        color:
                                                                            primaryColorApp,
                                                                        fontSize:
                                                                            12)),
                                                                const SizedBox(
                                                                    width: 10),
                                                                Expanded(
                                                                  child: Text(
                                                                      packing.referencia ??
                                                                          '',
                                                                      style: const TextStyle(
                                                                          color:
                                                                              black,
                                                                          fontSize:
                                                                              12)),
                                                                ),
                                                              ],
                                                            ),
                                                            Align(
                                                              alignment: Alignment
                                                                  .centerLeft,
                                                              child: Text(
                                                                  "Tipo de operación:",
                                                                  style: TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      color:
                                                                          primaryColorApp)),
                                                            ),
                                                            const SizedBox(
                                                                width: 10),
                                                            SizedBox(
                                                              width:
                                                                  size.width *
                                                                      0.9,
                                                              child: Text(
                                                                  packing.tipoOperacion ??
                                                                      " ",
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      color:
                                                                          black)),
                                                            ),
                                                            Align(
                                                              alignment: Alignment
                                                                  .centerLeft,
                                                              child: Text(
                                                                  "Contacto:",
                                                                  style: TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      color:
                                                                          primaryColorApp)),
                                                            ),
                                                            const SizedBox(
                                                                width: 10),
                                                            SizedBox(
                                                              width:
                                                                  size.width *
                                                                      0.9,
                                                              child: Text(
                                                                  packing.contactoName ??
                                                                      " ",
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      color:
                                                                          black)),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                      );
                                    },
                                  )
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
