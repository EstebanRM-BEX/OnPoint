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
import 'package:wms_app/src/presentation/views/recepcion/models/recepcion_response_batch_model.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/batchs/bloc/recepcion_batch_bloc.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/individual/screens/widgets/others/dialog_start_picking_widget.dart';
import 'package:wms_app/features/user/presentation/widgets/dialog_info_widget.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/dialog_loadingPorduct_widget.dart';
import 'package:wms_app/src/presentation/widgets/dialog_error_widget.dart';

class ListRecepctionBatchScreen extends StatefulWidget {
  const ListRecepctionBatchScreen({super.key});

  @override
  State<ListRecepctionBatchScreen> createState() =>
      _ListRecepctionBatchScreenState();
}

class _ListRecepctionBatchScreenState extends State<ListRecepctionBatchScreen> {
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
      'devolucion_batch',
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

  RecepcionBatchBloc get _bloc => context.read<RecepcionBatchBloc>();

  Iterable<ReceptionBatch> _pendientes(Iterable<ReceptionBatch> lista) =>
      lista.where((e) => e.isFinish == 0 || e.isFinish == null);

  /// Lo que se ve en pantalla: búsqueda + filtros + orden.
  List<ReceptionBatch> _visibles() => filtrarYOrdenarDevoluciones(
    _pendientes(_bloc.listReceptionBatchFilter),
    filtros: _bloc.filtrosDevolucion,
    userId: _userId,
    leer: datosDeDevolucionBatch,
  );

  void _cambiarFiltros(FiltrosDevolucion filtros) =>
      _bloc.add(FiltrosDevolucionBatchCambiados(filtros));

  void _filtrarPropietario() {
    showFiltroPropietarioSheet(
      context,
      propietarios: propietariosDe(
        _pendientes(_bloc.listReceptionBatch),
        datosDeDevolucionBatch,
      ),
      actual: _bloc.filtrosDevolucion.propietario,
      onElegido: (p) =>
          _cambiarFiltros(_bloc.filtrosDevolucion.conPropietario(p)),
    );
  }

  void _limpiarBusqueda() {
    _bloc.searchControllerRecepcionBatch.clear();
    _bloc.add(SearchReceptionEvent(''));
  }

  void _volver() {
    _limpiarBusqueda();
    _cambiarFiltros(const FiltrosDevolucion());
    goToScreen(context, '/home');
  }

  void _refrescar() {
    _limpiarBusqueda();
    _bloc.add(FetchRecepcionBatchEvent(isLoadinDialog: false));
  }

  void _onEscaneo(String valor) {
    // Con un diálogo encima no se abre otra devolución.
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final coincidencias = coincidenciasDeEscaneo(
      _visibles(),
      valor,
      datosDeDevolucionBatch,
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
      _bloc.searchControllerRecepcionBatch.text = valor;
      _bloc.add(SearchReceptionEvent(valor));
      return;
    }
    _onTapDevolucion(coincidencias.first);
  }

  /// Sin responsable → confirmar y asignar; si no, se abre directo.
  void _onTapDevolucion(ReceptionBatch devolucion) {
    final bloc = _bloc;
    //cargamos los permisos del usuario
    bloc.add(LoadConfigurationsUserReception());

    debugPrint('ordenCompra: ${devolucion.toMap()}');
    //validamos si tiene responsable
    if (devolucion.responsableId == 0 || devolucion.responsableId == null) {
      //no tiene responsable
      showDialog(
        context: context,
        barrierDismissible:
            false, // No permitir que el usuario cierre el diálogo manualmente
        builder: (dialogContext) => DialogAsignUserWidget(
          title:
              'Esta seguro de tomar esta recepcion por batch, una vez aceptada no podrá ser cancelada desde la app, una vez asignada se registrará el tiempo de inicio de la operación.',
          onCancel: () {
            Navigator.pop(dialogContext);
            _scanFocus.requestFocus();
          },
          onAccepted: () async {
            _limpiarBusqueda();
            //asignamos el responsable a esa orden de entrada
            bloc.add(AssignUserToReception(devolucion));
            Navigator.pop(dialogContext);
          },
        ),
      );
    } else {
      //tiene ya un responsable
      bloc.add(GetPorductsToEntradaBatch(devolucion.id ?? 0));
      bloc.add(CurrentOrdenesCompraBatch(devolucion));
      goToScreen(context, 'recepcion-batch', arguments: [devolucion, 0]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return WillPopScope(
      onWillPop: () async {
        return false;
      },
      child: BlocConsumer<RecepcionBatchBloc, RecepcionBatchState>(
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
            context.read<RecepcionBatchBloc>().add(
              GetPorductsToEntradaBatch(state.ordenCompra.id ?? 0),
            );
            context.read<RecepcionBatchBloc>().add(
              CurrentOrdenesCompraBatch(state.ordenCompra),
            );
            goToScreen(
              context,
              'recepcion-batch',
              arguments: [state.ordenCompra, 0],
            );
          } else if (state is FetchRecepcionBatchLoading) {
            showDialog(
              context: context,
              barrierDismissible: false,
              builder: (context) =>
                  const DialogLoading(message: 'Cargando recepciones...'),
            );
          } else if (state is FetchRecepcionBatchFailure) {
            Navigator.pop(context);
            showScrollableErrorDialog(state.error);
          } else if (state is FetchRecepcionBatchSuccessFromBD) {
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
          final recepcionBatch = _visibles();
          final filtros = _bloc.filtrosDevolucion;
          return Scaffold(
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
                      title: 'DEVOLUCIONES BATCH',
                      onBack: _volver,
                      onRefresh: _refrescar,
                      onPropietarioActivoTap: filtros.propietario == null
                          ? null
                          : _filtrarPropietario,
                      menu: OrdenDevolucionesMenu(
                        filtros: filtros,
                        onCambiado: _cambiarFiltros,
                        onFiltrarPropietario: _filtrarPropietario,
                        mostrarBackorder: false,
                      ),
                    ),

                    //*barra buscar
                    ClusterSearchDock(
                      controller: _bloc.searchControllerRecepcionBatch,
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
                          _bloc.add(SearchReceptionEvent(value)),
                      onCleared: () {
                        _limpiarBusqueda();
                        _scanFocus.requestFocus();
                      },
                      onActivateScanner: () => _scanFocus.requestFocus(),
                    ),
                    (recepcionBatch.isEmpty)
                        ? Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.max,
                              children: [
                                const Text(
                                  'No hay recepciones',
                                  style: TextStyle(fontSize: 14, color: grey),
                                ),
                                const Text(
                                  'Intente buscar otra recepcion',
                                  style: TextStyle(fontSize: 12, color: grey),
                                ),
                              ],
                            ),
                          )
                        : Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.only(top: 2),
                              itemCount: recepcionBatch.length,
                              itemBuilder: (BuildContext contextList, int index) {
                                return Padding(
                                  padding: const EdgeInsets.only(
                                    left: 10,
                                    right: 10,
                                  ),
                                  child: Card(
                                    elevation: 3,
                                    color:
                                        recepcionBatch[index]
                                                .startTimeReception !=
                                            ""
                                        ? primaryColorAppLigth
                                        : recepcionBatch[index].isFinish == 1
                                        ? Colors.green[200]
                                        : white,
                                    child: ListTile(
                                      trailing: Icon(
                                        Icons.arrow_forward_ios,
                                        color: primaryColorApp,
                                      ),
                                      title: Text(
                                        recepcionBatch[index].name ?? '',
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
                                                  'T. entrada:',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: primaryColorApp,
                                                  ),
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    recepcionBatch[index]
                                                            .pickingType ??
                                                        "",
                                                    maxLines: 2,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: black,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Visibility(
                                            visible: 
                                            recepcionBatch[index].manejoPropietario ==
                                                    1 ||
                                                recepcionBatch[index]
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
                                                  Expanded(
                                                    child: Text(
                                                      recepcionBatch[index]
                                                              .propietario ??
                                                          "Sin propietario",
                                                      maxLines: 2,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: red,
                                                      ),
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
                                                  recepcionBatch[index]
                                                              .priority ==
                                                          '1'
                                                      ? 'Alta'
                                                      : 'Normal',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        recepcionBatch[index]
                                                                .priority ==
                                                            '1'
                                                        ? red
                                                        : black,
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
                                                  recepcionBatch[index]
                                                              .fechaCreacion !=
                                                          null
                                                      ? DateFormat(
                                                          'dd/MM/yyyy hh:mm ',
                                                        ).format(
                                                          DateTime.parse(
                                                            recepcionBatch[index]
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
                                              recepcionBatch[index].proveedor ??
                                                  '',
                                              style: TextStyle(
                                                color: black,
                                                fontSize: 12,
                                              ),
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
                                              recepcionBatch[index]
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
                                                  Icons.person,
                                                  color: primaryColorApp,
                                                  size: 15,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  recepcionBatch[index]
                                                              .responsable ==
                                                          ""
                                                      ? 'sin responsable'
                                                      : recepcionBatch[index]
                                                                .responsable ??
                                                            '',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        recepcionBatch[index]
                                                                .responsable ==
                                                            ""
                                                        ? Colors.red
                                                        : black,
                                                  ),
                                                ),
                                                const Spacer(),
                                                recepcionBatch[index]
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
                                                                        'Este orden fue iniciada a las ${recepcionBatch[index].startTimeReception}',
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
                                      onTap: () => _onTapDevolucion(
                                        recepcionBatch[index],
                                      ),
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
          );
        },
      ),
    );
  }
}
