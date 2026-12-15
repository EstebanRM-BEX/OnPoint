// ignore_for_file: unrelated_type_equality_checks, use_build_context_synchronously

import 'package:wms_app/core/utils/apertura_documento.dart';
import 'package:flutter/material.dart';
import 'package:wms_app/shared/utils/app_navigation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/interfaces/i_audio_service.dart';
import 'package:wms_app/core/interfaces/i_vibration_service.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/expedition/presentation/widgets/expedicion_list_header_widget.dart';
import 'package:wms_app/features/packing_pedido/presentation/widgets/list/filtro_propietario_sheet.dart';
import 'package:wms_app/features/picking_cluster/presentation/screens/picking_cluster/widgets/cluster_search_dock.dart';
import 'package:wms_app/features/picking_cluster/presentation/widgets/cluster_palette.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/shared/widgets/barcode_scanner_widget.dart';
import 'package:wms_app/src/presentation/views/recepcion/filtros_devolucion/datos_devolucion_mappers.dart';
import 'package:wms_app/src/presentation/views/recepcion/filtros_devolucion/filtros_devolucion.dart';
import 'package:wms_app/src/presentation/views/recepcion/filtros_devolucion/widgets/orden_devoluciones_menu.dart';
import 'package:wms_app/core/utils/widgets/dialog_dispositivo_no_autorizado_widget.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/src/presentation/views/recepcion/models/recepcion_response_model.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/individual/screens/bloc/recepcion_bloc.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/individual/screens/widgets/others/dialog_start_picking_widget.dart';
import 'package:wms_app/features/user/presentation/bloc/user_bloc.dart';
import 'package:wms_app/features/user/presentation/widgets/dialog_info_widget.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/dialog_loadingPorduct_widget.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/dialog_start_picking_widget.dart';
import 'package:wms_app/src/presentation/widgets/dialog_error_widget.dart';

class ListDevolutionsScreen extends StatefulWidget {
  const ListDevolutionsScreen({super.key});

  @override
  State<ListDevolutionsScreen> createState() => _ListDevolutionsScreenState();
}

class _ListDevolutionsScreenState extends State<ListDevolutionsScreen> {
  final _searchFocus = FocusNode();
  final _scanController = TextEditingController();
  final _scanFocus = FocusNode();

  /// Usuario de la sesión, para el filtro "Mis devoluciones".
  int _userId = 0;

  @override
  void initState() {
    super.initState();
    // Documento pedido desde el asistente: se abre con el mismo flujo del escaneo.
    AperturaDocumento.esperar(
      'devolucion_individual',
      listo: () => _visibles().isNotEmpty,
      abrir: (n) => _onEscaneo(n),
      vivo: () => mounted,
    );
    PrefUtils.getUserId().then((id) {
      if (mounted) setState(() => _userId = id);
    });
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    _scanController.dispose();
    _scanFocus.dispose();
    super.dispose();
  }

  RecepcionBloc get _bloc => context.read<RecepcionBloc>();

  Iterable<ResultEntrada> _pendientes(Iterable<ResultEntrada> lista) =>
      lista.where((e) => e.isFinish == 0 || e.isFinish == null);

  /// Lo que se ve en pantalla: búsqueda + filtros + orden.
  List<ResultEntrada> _visibles() => filtrarYOrdenarDevoluciones(
    _pendientes(_bloc.listFiltersDevolutions),
    filtros: _bloc.filtrosDevolucion,
    userId: _userId,
    leer: datosDeDevolucion,
  );

  void _cambiarFiltros(FiltrosDevolucion filtros) =>
      _bloc.add(FiltrosDevolucionCambiados(filtros));

  void _filtrarPropietario() {
    showFiltroPropietarioSheet(
      context,
      propietarios: propietariosDe(
        _pendientes(_bloc.listDevolutions),
        datosDeDevolucion,
      ),
      actual: _bloc.filtrosDevolucion.propietario,
      onElegido: (p) =>
          _cambiarFiltros(_bloc.filtrosDevolucion.conPropietario(p)),
    );
  }

  void _limpiarBusqueda() {
    _bloc.searchControllerDev.clear();
    _bloc.add(SearchDevolucionEvent(''));
  }

  void _volver() {
    _limpiarBusqueda();
    _cambiarFiltros(const FiltrosDevolucion());
    goToScreen(context, '/home');
  }

  Future<void> _refrescar() async {
    final bloc = _bloc;
    _limpiarBusqueda();
    await DataBaseSqlite().deleRecepcion('dev');
    bloc.add(FetchDevoluciones(false));
  }

  void _onEscaneo(String valor) {
    // Con un diálogo encima no se abre otra devolución.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final coincidencias = coincidenciasDeEscaneo(
      _visibles(),
      valor,
      datosDeDevolucion,
    );
    if (coincidencias.isEmpty) {
      getIt<IAudioService>().playErrorSound();
      getIt<IVibrationService>().vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Devolución no encontrada en la lista')),
      );
      return;
    }
    // Código compartido por varias: se filtran para que el operario elija.
    if (coincidencias.length > 1) {
      _bloc.searchControllerDev.text = valor;
      _bloc.add(SearchDevolucionEvent(valor));
      return;
    }
    _onTapDevolucion(coincidencias.first);
  }

  /// Sin responsable → confirmar y asignar; si no, validar el inicio y abrir.
  void _onTapDevolucion(ResultEntrada devolucion) {
    debugPrint('ordenCompra: ${devolucion.toMap()}');
    final bloc = _bloc;
    //cargamos los permisos del usuario
    bloc.add(LoadConfigurationsUserOrder());

    //verficamos is la orden de entrada tiene ya un responsable
    if (devolucion.responsableId == null || devolucion.responsableId == 0) {
      showDialog(
        context: context,
        barrierDismissible:
            false, // No permitir que el usuario cierre el diálogo manualmente
        builder: (dialogContext) => DialogAsignUserWidget(
          title:
              'Esta seguro de tomar esta orden, una vez aceptada no podrá ser cancelada desde la app, una vez asignada se registrará el tiempo de inicio de la operación.',
          onCancel: () {
            Navigator.pop(dialogContext);
            _scanFocus.requestFocus();
          },
          onAccepted: () async {
            _limpiarBusqueda();
            //asignamos el responsable a esa orden de entrada
            bloc.add(AssignUserToOrder(devolucion));
            Navigator.pop(dialogContext);
          },
        ),
      );
    } else {
      validateTime(devolucion, context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return BlocConsumer<RecepcionBloc, RecepcionState>(
      listener: (context, state) {
        if (state is AssignUserToOrderFailure) {
          Get.snackbar(
            '360 Software Informa',
            state.error,
            backgroundColor: white,
            colorText: primaryColorApp,
            icon: Icon(Icons.error, color: Colors.red),
          );
        } else if (state is NeedUpdateVersionState) {
          Get.snackbar(
            '360 Software Informa',
            'Hay una nueva versión disponible. Actualiza desde la configuración de la app, pulsando el nombre de usuario en el Home',
            backgroundColor: white,
            colorText: primaryColorApp,
            icon: Icon(Icons.error, color: Colors.amber),
            showProgressIndicator: true,
            duration: Duration(seconds: 5),
          );
        } else if (state is AssignUserToOrderSuccess) {
          Get.snackbar(
            '360 Software Informa',
            "Se ha asignado el responsable correctamente",
            backgroundColor: white,
            colorText: primaryColorApp,
            icon: Icon(Icons.error, color: Colors.green),
          );
          context.read<RecepcionBloc>().add(
            GetPorductsToEntrada(state.ordenCompra.id ?? 0, 'dev'),
          );
          context.read<RecepcionBloc>().add(
            CurrentOrdenesCompra(state.ordenCompra),
          );
          goToScreen(
            context,
            'recepcion',
            arguments: [state.ordenCompra, 0],
          );
        } else if (state is FetchDevolucionesLoading) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) =>
                const DialogLoading(message: 'Cargando recepciones...'),
          );
        } else if (state is FetchDevolucionesFailure) {
          Navigator.pop(context);
          showScrollableErrorDialog(state.error);
        } else if (state is FetchDevolucionesSuccess) {
          if (state.ordenesCompra.isEmpty) {
            Get.snackbar(
              '360 Software Informa',
              "No hay recepciones disponibles",
              backgroundColor: white,
              colorText: primaryColorApp,
              icon: Icon(Icons.error, color: Colors.amber),
            );
          }
          Navigator.pop(context);
        } else if (state is DeviceNotAuthorized) {
          Navigator.pop(context);
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => const DialogUnauthorizedDevice(),
          );
        }
      },
      builder: (context, state) {
        final ordenCompra = _visibles();
        final filtros = _bloc.filtrosDevolucion;
        return WillPopScope(
          onWillPop: () async {
            return false;
          },
          child: Scaffold(
            backgroundColor: ClusterPalette.surface,
            body: SafeArea(
              top: false,
              child: SizedBox(
                width: size.width * 1,
                height: size.height * 1,
                child: Column(
                  children: [
                    //* appbar
                    ExpedicionListHeaderWidget(
                      title: 'DEVOLUCIONES',
                      onBack: _volver,
                      onRefresh: _refrescar,
                      onPropietarioActivoTap: filtros.propietario == null
                          ? null
                          : _filtrarPropietario,
                      menu: OrdenDevolucionesMenu(
                        filtros: filtros,
                        onCambiado: _cambiarFiltros,
                        onFiltrarPropietario: _filtrarPropietario,
                      ),
                    ),
                    //*barra buscar
                    ClusterSearchDock(
                      controller: _bloc.searchControllerDev,
                      searchFocusNode: _searchFocus,
                      scannerFocusNode: _scanFocus,
                      hintText: 'Escanear o buscar devolución',
                      scanner: BarcodeScannerField(
                        controller: _scanController,
                        focusNode: _scanFocus,
                        clearOnScan: true,
                        refocusOnScan: true,
                        onBarcodeScanned: (value, _) => _onEscaneo(value),
                      ),
                      onChanged: (value) =>
                          _bloc.add(SearchDevolucionEvent(value)),
                      onCleared: () {
                        _limpiarBusqueda();
                        _scanFocus.requestFocus();
                      },
                      onActivateScanner: () => _scanFocus.requestFocus(),
                    ),
                    (ordenCompra.isEmpty)
                        ? Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.max,
                              children: [
                                const Text(
                                  'No hay devoluciones',
                                  style: TextStyle(fontSize: 14, color: grey),
                                ),
                                const Text(
                                  'Intente buscar otra devolucion',
                                  style: TextStyle(fontSize: 12, color: grey),
                                ),
                                Visibility(
                                  visible: context
                                      .read<UserBloc>()
                                      .fabricante
                                      .contains("Zebra"),
                                  child: Container(height: 60),
                                ),
                              ],
                            ),
                          )
                        : Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.only(top: 2),
                              itemCount: ordenCompra.length,
                              itemBuilder: (BuildContext contextList, int index) {
                                return Padding(
                                  padding: const EdgeInsets.only(
                                    left: 10,
                                    right: 10,
                                  ),
                                  child: Card(
                                    elevation: 3,
                                    color:
                                        ordenCompra[index].startTimeReception !=
                                                "" &&
                                            ordenCompra[index].responsableId !=
                                                0
                                        ? primaryColorAppLigth
                                        : ordenCompra[index].isFinish == 1
                                        ? Colors.green[200]
                                        : white,
                                    child: ListTile(
                                      trailing: Icon(
                                        Icons.arrow_forward_ios,
                                        color: primaryColorApp,
                                      ),
                                      title: Text(
                                        ordenCompra[index].name ?? '',
                                        style: TextStyle(
                                          color: primaryColorApp,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      subtitle: Column(
                                        children: [
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                Text(
                                                  'Tipo de entrada: ',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: primaryColorApp,
                                                  ),
                                                ),
                                                Text(
                                                  ordenCompra[index]
                                                          .pickingType ??
                                                      "",
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: black,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Visibility(
                                            visible:
                                                ordenCompra[index]
                                                        .manejoPropietario ==
                                                    1 ||
                                                ordenCompra[index]
                                                        .manejoPropietario ==
                                                    true,
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: Row(
                                                children: [
                                                  Text(
                                                    'Propietario: ',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: primaryColorApp,
                                                    ),
                                                  ),
                                                  Text(
                                                    ordenCompra[index]
                                                            .propietario ??
                                                        "Sin propietario",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: red,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                Text(
                                                  'Prioridad: ',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: primaryColorApp,
                                                  ),
                                                ),
                                                Text(
                                                  ordenCompra[index].priority ==
                                                          '0'
                                                      ? 'Normal'
                                                      : 'Alta'
                                                            "",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        ordenCompra[index]
                                                                .priority ==
                                                            '0'
                                                        ? black
                                                        : red,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Divider(
                                            color: black,
                                            thickness: 1,
                                            height: 5,
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.calendar_month_sharp,
                                                  color: primaryColorApp,
                                                  size: 15,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  ordenCompra[index]
                                                              .fechaCreacion !=
                                                          null
                                                      ? DateFormat(
                                                          'dd/MM/yyyy hh:mm ',
                                                        ).format(
                                                          DateTime.parse(
                                                            ordenCompra[index]
                                                                .fechaCreacion!,
                                                          ),
                                                        )
                                                      : "Sin fecha",
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: black,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              ordenCompra[index].proveedor ??
                                                  '',
                                              style: TextStyle(
                                                color: black,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.receipt,
                                                  color: primaryColorApp,
                                                  size: 15,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  ordenCompra[index]
                                                              .purchaseOrderName ==
                                                          ""
                                                      ? 'Sin orden de compra'
                                                      : ordenCompra[index]
                                                                .purchaseOrderName ??
                                                            '',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: black,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Visibility(
                                            visible:
                                                ordenCompra[index]
                                                    .backorderId !=
                                                0,
                                            child: Row(
                                              children: [
                                                Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Icon(
                                                    Icons.file_copy_rounded,
                                                    color: primaryColorApp,
                                                    size: 15,
                                                  ),
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  ordenCompra[index]
                                                          .backorderName ??
                                                      '',
                                                  style: TextStyle(
                                                    color: black,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              'Ubicacion destino: ',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: primaryColorApp,
                                              ),
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              ordenCompra[index]
                                                      .locationDestName ??
                                                  '',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: black,
                                              ),
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.add,
                                                  color: primaryColorApp,
                                                  size: 15,
                                                ),
                                                const SizedBox(width: 5),
                                                const Text(
                                                  "Cantidad de lineas: ",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: black,
                                                  ),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    ordenCompra[index]
                                                        .numeroLineas
                                                        .toString(),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: primaryColorApp,
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.add,
                                                  color: primaryColorApp,
                                                  size: 15,
                                                ),
                                                const SizedBox(width: 5),
                                                const Text(
                                                  "Cantidad unidades: ",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: black,
                                                  ),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    ordenCompra[index]
                                                        .numeroItems
                                                        .toString(),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: primaryColorApp,
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.person,
                                                  color: primaryColorApp,
                                                  size: 15,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  ordenCompra[index]
                                                              .responsable ==
                                                          ""
                                                      ? 'sin responsable'
                                                      : ordenCompra[index]
                                                                .responsable ??
                                                            '',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        ordenCompra[index]
                                                                .responsable ==
                                                            ""
                                                        ? Colors.red
                                                        : black,
                                                  ),
                                                ),
                                                const Spacer(),
                                                ordenCompra[index]
                                                            .startTimeReception !=
                                                        ""
                                                    ? Padding(
                                                        padding:
                                                            const EdgeInsets.only(
                                                              left: 5,
                                                            ),
                                                        child: GestureDetector(
                                                          onTap: () {
                                                            showDialog(
                                                              context: context,
                                                              builder:
                                                                  (
                                                                    context,
                                                                  ) => DialogInfo(
                                                                    title:
                                                                        'Tiempo de inicio de operacion',
                                                                    body:
                                                                        'Este orden fue iniciada a las ${ordenCompra[index].startTimeReception}',
                                                                  ),
                                                            );
                                                          },
                                                          child: Icon(
                                                            Icons.timer_sharp,
                                                            color: black,
                                                            size: 15,
                                                          ),
                                                        ),
                                                      )
                                                    : const SizedBox(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      onTap: () =>
                                          _onTapDevolucion(ordenCompra[index]),
                                    ),
                                  ),
                                );
                              },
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

  void validateTime(ResultEntrada ordenCompra, BuildContext context) {
    final recepcionBloc = context.read<RecepcionBloc>();

    if (ordenCompra.startTimeReception == "" ||
        ordenCompra.startTimeReception == null) {
      showDialog(
        context: context,
        barrierDismissible:
            false, // No permitir que el usuario cierre el diálogo manualmente
        builder: (dialogContext) => DialogStartTimeWidget(
          onAccepted: () async {
            recepcionBloc.searchControllerDev.clear();
            recepcionBloc.add(SearchDevolucionEvent(''));
            recepcionBloc.add(
              StartOrStopTimeOrder(ordenCompra.id ?? 0, "start_time_reception"),
            );
            recepcionBloc.add(GetPorductsToEntrada(ordenCompra.id ?? 0, 'dev'));
            recepcionBloc.add(CurrentOrdenesCompra(ordenCompra));
            Navigator.pop(dialogContext);
            if (mounted) {
              goToScreen(
                context,
                'recepcion',
                arguments: [ordenCompra, 0],
              );
            }
          },
          title: 'Iniciar Recepcion',
        ),
      );
    } else {
      recepcionBloc.searchControllerDev.clear();
      recepcionBloc.add(SearchDevolucionEvent(''));
      recepcionBloc.add(GetPorductsToEntrada(ordenCompra.id ?? 0, 'dev'));
      //traemos la orden de entrada actual desde la bd actualizada
      recepcionBloc.add(CurrentOrdenesCompra(ordenCompra));
      goToScreen(
        context,
        'recepcion',
        arguments: [ordenCompra, 0],
      );
    }
  }
}
