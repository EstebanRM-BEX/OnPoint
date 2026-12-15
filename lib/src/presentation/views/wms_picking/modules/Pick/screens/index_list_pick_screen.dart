import 'package:wms_app/core/interfaces/i_vibration_service.dart';
import 'package:wms_app/shared/utils/app_navigation.dart';
import 'package:wms_app/core/interfaces/i_audio_service.dart';
import 'package:wms_app/injection_container.dart';
// ignore_for_file: no_leading_underscores_for_local_identifiers, use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_holo_date_picker/date_picker.dart';
import 'package:flutter_holo_date_picker/i18n/date_picker_i18n.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/presentation/global/blocs/network/connection_status_cubit.dart';
import 'package:wms_app/src/presentation/providers/network/cubit/warning_widget_cubit.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/individual/screens/widgets/others/dialog_start_picking_widget.dart';
import 'package:wms_app/features/user/presentation/widgets/dialog_info_widget.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/dialog_start_picking_widget.dart';
import 'package:wms_app/shared/widgets/loading_dialog_mixin.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Pick/bloc/picking_pick_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Pick/models/response_pick_model.dart';
import 'package:wms_app/shared/widgets/barcode_scanner_widget.dart';
import 'package:wms_app/src/presentation/widgets/dialog_error_widget.dart';
import 'package:wms_app/src/presentation/widgets/dynamic_SearchBar_widget.dart';

class IndexListPickScreen extends StatefulWidget {
  const IndexListPickScreen({super.key});

  @override
  State<IndexListPickScreen> createState() => _IndexListPickScreenState();
}

class _IndexListPickScreenState extends State<IndexListPickScreen>
    with LoadingDialogMixin {
  final IAudioService _audioService = getIt<IAudioService>();
  final IVibrationService _vibrationService = getIt<IVibrationService>();
  final FocusNode focusNodeBuscar = FocusNode();
  final TextEditingController _controllerToDo = TextEditingController();
  bool _isProcessing = false;
  String? _selectedPropietario;

  List<String> _getPropietarios(List<ResultPick> picks) {
    final set = <String>{};
    for (final p in picks) {
      final prop = p.propietario;
      if (prop != null && prop.isNotEmpty) set.add(prop);
    }
    return set.toList()..sort();
  }

  void _showPropietarioFilter(List<ResultPick> picks) {
    final propietarios = _getPropietarios(picks);
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Filtrar por propietario',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  RadioListTile<String?>(
                    title: const Text('Todos'),
                    value: null,
                    groupValue: _selectedPropietario,
                    onChanged: (v) {
                      setModalState(() {});
                      setState(() => _selectedPropietario = v);
                      Navigator.pop(ctx);
                    },
                  ),
                  ...propietarios.map(
                    (prop) => RadioListTile<String?>(
                      title: Text(prop),
                      value: prop,
                      groupValue: _selectedPropietario,
                      onChanged: (v) {
                        setModalState(() {});
                        setState(() => _selectedPropietario = v);
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() => focusNodeBuscar.requestFocus());
  }

  @override
  void dispose() {
    focusNodeBuscar.dispose();
    _controllerToDo.dispose();
    super.dispose();
  }

  void validateBarcode(String value, BuildContext context) {
    final bloc = context.read<PickingPickBloc>();
    final scan = (bloc.scannedValue5.isEmpty ? value : bloc.scannedValue5)
        .trim()
        .toLowerCase();

    _controllerToDo.clear();
    debugPrint('🔎 Scan barcode (batch picking): $scan');

    final listOfPick = bloc.listOfPick;

    void processBatch(ResultPick batch) {
      try {
        _handleTap(context, context, batch);
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error al cargar los datos'),
            duration: Duration(seconds: 4),
          ),
        );
      }
    }

    // Buscar el pick usando el código de barras o el nombre
    final pick = listOfPick.firstWhere(
      (b) =>
          b.name?.toLowerCase() == scan || b.zonaEntrega?.toLowerCase() == scan,
      orElse: () => ResultPick(),
    );

    if (pick.id != null) {
      debugPrint(
        '🔎 pick encontrado : ${pick.id} ${pick.name} - ${pick.zonaEntrega}',
      );
      processBatch(pick);
      return;
    } else {
      _audioService.playErrorSound();
      _vibrationService.vibrate();
      Future.microtask(() => focusNodeBuscar.requestFocus());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick no encontrado en la lista')),
      );
    }
  }

  void _handleTap(
    BuildContext context,
    BuildContext contextBuilder,
    dynamic batch,
  ) async {
    if (_isProcessing) return;

    setState(() => _isProcessing = true);

    debugPrint("Batch: ${batch.toMap()}");
    final bloc = context.read<PickingPickBloc>();

    try {
      // Lógica para asignar responsable si no existe
      if (batch.responsableId == null || batch.responsableId == 0) {
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => DialogAsignUserWidget(
            title:
                'Esta seguro de tomar este pick, una vez aceptado no podrá ser cancelada desde la app, una vez asignada se registrará el tiempo de inicio de la operación.',
            onCancel: () {
              Future.microtask(() => focusNodeBuscar.requestFocus());
              Navigator.pop(dialogContext);
            },
            onAccepted: () async {
              bloc.add(AssignUserToTransfer(batch.id ?? 0));
              Navigator.pop(dialogContext);
            },
          ),
        );
        bloc.searchPickController.clear();
        return;
      }

      // Lógica para iniciar la transferencia si el tiempo no ha comenzado
      if (batch.startTimeTransfer == "") {
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => DialogStartTimeWidget(
            title: 'Iniciar Pick',
            onAccepted: () async {
              bloc.add(
                StartOrStopTimeTransfer(batch.id ?? 0, 'start_time_transfer'),
              );
              Navigator.pop(dialogContext);
            },
          ),
        );
      }

      bloc.searchPickController.clear();
      bloc.add(FetchPickWithProductsEvent(batch.id ?? 0));
      bloc.add(LoadConfigurationsUser());

      _goBatchInfo(contextBuilder, bloc, batch);
    } catch (e) {
      ScaffoldMessenger.of(contextBuilder).showSnackBar(
        const SnackBar(
          content: Text('Error al cargar los datos'),
          duration: Duration(seconds: 4),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _goBatchInfo(
    BuildContext context,
    PickingPickBloc batchBloc,
    ResultPick batch,
  ) async {
    showLoadingDialog('Cargando interfaz...');

    await Future.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    hideLoadingDialog(); // cerramos el loading

    // ✅ Verificamos que el batch cargó TODA su info antes de entrar.
    // Si no cargó (o cargó otro batch), no dejamos acceder y volvemos al listado.
    final bool loaded = batchBloc.pickWithProducts.pick != null &&
        batchBloc.pickWithProducts.pick?.id == batch.id &&
        (batchBloc.pickWithProducts.products?.isNotEmpty ?? false);

    if (!loaded) {
      _audioService.playErrorSound();
      _vibrationService.vibrate();
      showScrollableErrorDialog(
        'No se pudo cargar la información del pick. Intenta nuevamente.',
      );
      Future.microtask(() => focusNodeBuscar.requestFocus());
      return;
    }

    if (batch.isSeparate != 1) {
      batchBloc.searchPickController.clear();
      goToScreen(
        context,
        'scan-product-pick',
        arguments: [true],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return WillPopScope(
      onWillPop: () async {
        return false;
      },
      child: BlocConsumer<PickingPickBloc, PickingPickState>(
        listener: (context, state) {
          if (state is NeedUpdateVersionState) {
            Get.snackbar(
              '360 Software Informa',
              'Hay una nueva versión disponible. Actualiza desde la configuración de la app, pulsando el nombre de usuario en el Home',
              backgroundColor: white,
              colorText: primaryColorApp,
              icon: Icon(Icons.error, color: Colors.amber),
              showProgressIndicator: true,
              duration: Duration(seconds: 5),
            );
          }

          //recarga bloqueada: hay productos escaneados sin enviar (offline)
          if (state is PickingOkBlockedPendingSendPick) {
            hideLoadingDialog();
            Get.snackbar(
              '360 Software Informa',
              'No se puede recargar sin conexión: tienes ${state.pendientes} producto(s) pendiente(s) de enviar. Se sincronizarán al recuperar la conexión.',
              backgroundColor: white,
              colorText: primaryColorApp,
              duration: const Duration(seconds: 4),
              icon: const Icon(Icons.cloud_off, color: Colors.orange),
            );
          }

          //resultado de la sincronización de pendientes
          if (state is SyncPendingProductsPickSuccess) {
            Get.snackbar(
              '360 Software Informa',
              'Sincronizados ${state.enviados}/${state.total} producto(s) pendiente(s).',
              backgroundColor: white,
              colorText: primaryColorApp,
              icon: const Icon(Icons.cloud_done, color: Colors.green),
            );
          }

          if (state is AssignUserToPickError) {
            hideLoadingDialog();
            showScrollableErrorDialog(state.error);
          }

          if (state is AssignUserToPickLoading) {
            showLoadingDialog('Cargando interfaz...');
          }

          if (state is AssignUserToPickSuccess) {
            hideLoadingDialog();
            context.read<PickingPickBloc>().add(
              FetchPickWithProductsEvent(state.id),
            );
            context.read<PickingPickBloc>().add(LoadConfigurationsUser());
            goToScreen(
              context,
              'scan-product-pick',
              arguments: [true],
            );
          }
        },
        builder: (context, state) {
          final bloc = context.read<PickingPickBloc>();

          List<ResultPick> listToShow = bloc.listOfPickFiltered
              .where((batch) => batch.isSeparate == 0)
              .where((batch) {
                if (_selectedPropietario == null) return true;
                return batch.propietario == _selectedPropietario;
              })
              .toList();

          return Scaffold(
            backgroundColor: primaryColorApp,
            body: SafeArea(
              child: Container(
                padding: const EdgeInsets.only(bottom: 10),
                color: Colors.white,
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: primaryColorApp,
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(20),
                          bottomRight: Radius.circular(20),
                        ),
                      ),
                      child: BlocBuilder<ConnectionStatusCubit, ConnectionStatus>(
                        builder: (context, status) {
                          return Column(
                            children: [
                              const WarningWidgetCubit(),
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 10,
                                  right: 10,
                                  bottom: 0,
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                            Icons.arrow_back,
                                            color: white,
                                          ),
                                          onPressed: () {
                                            goToScreen(
                                              context,
                                              '/home',
                                            );
                                          },
                                        ),
                                        GestureDetector(
                                          onTap: () async {
                                            if (_isProcessing ||
                                                bloc.state
                                                    is PickingPickLoading ||
                                                bloc.state
                                                    is PickingPickBDLoading) {
                                              return;
                                            }
                                            setState(
                                              () => _isProcessing = true,
                                            );
                                            try {
                                              bloc.add(
                                                FetchPickingPickEvent(true),
                                              );
                                            } finally {
                                              if (mounted) {
                                                setState(
                                                  () => _isProcessing = false,
                                                );
                                              }
                                            }
                                          },
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              left: size.width * 0.15,
                                            ),
                                            child: Row(
                                              children: [
                                                const Text(
                                                  'PICK PEDIDO',
                                                  style: TextStyle(
                                                    color: white,
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                const SizedBox(width: 5),
                                                const Icon(
                                                  Icons.refresh,
                                                  color: white,
                                                  size: 20,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        PopupMenuButton<String>(
                                          tooltip: 'Filtros y ordenamiento',
                                          icon: Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              const Icon(
                                                Icons.more_vert,
                                                color: white,
                                                size: 24,
                                              ),
                                              if (bloc.tieneFiltroActivo ||
                                                  _selectedPropietario != null)
                                                Positioned(
                                                  top: 0,
                                                  right: 0,
                                                  child: Container(
                                                    width: 9,
                                                    height: 9,
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFF00E676),
                                                      shape: BoxShape.circle,
                                                      border: Border.all(
                                                        color: primaryColorApp,
                                                        width: 1.5,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          onSelected: (value) {
                                            switch (value) {
                                              case 'clear_filters':
                                                setState(() => _selectedPropietario = null);
                                                bloc.add(ResetSortAndFiltersPickListEvent());
                                                break;
                                              case 'priority_high':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'priority',
                                                    false,
                                                  ),
                                                );
                                                break;
                                              case 'priority_normal':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'priority',
                                                    true,
                                                  ),
                                                );
                                                break;
                                              case 'date_asc':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'date',
                                                    true,
                                                  ),
                                                );
                                                break;
                                              case 'date_desc':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'date',
                                                    false,
                                                  ),
                                                );
                                                break;
                                              case 'name_asc':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'name',
                                                    true,
                                                  ),
                                                );
                                                break;
                                              case 'name_desc':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'name',
                                                    false,
                                                  ),
                                                );
                                                break;
                                              case 'backorder_desc':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'backorder',
                                                    false,
                                                  ),
                                                );
                                                break;
                                              case 'backorder_asc':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'backorder',
                                                    true,
                                                  ),
                                                );
                                                break;
                                              case 'secuencia_asc':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'secuencia',
                                                    true,
                                                  ),
                                                );
                                                break;
                                              case 'secuencia_desc':
                                                bloc.add(
                                                  SortPickListEvent(
                                                    'secuencia',
                                                    false,
                                                  ),
                                                );
                                                break;
                                              case 'filter_propietario':
                                                _showPropietarioFilter(
                                                  bloc.listOfPickFiltered
                                                      .where((b) => b.isSeparate == 0)
                                                      .toList(),
                                                );
                                                break;
                                            }
                                          },
                                          itemBuilder: (BuildContext context) {
                                            const Color activeColor =
                                                primaryColorApp;
                                            const Color inactiveColor = black;

                                            bool isOptionActive(String key) {
                                              return switch (key) {
                                                'priority_high' =>
                                                  bloc.ordenPrioridad == false,
                                                'priority_normal' =>
                                                  bloc.ordenPrioridad == true,
                                                'date_asc' =>
                                                  bloc.ordenFecha == true,
                                                'date_desc' =>
                                                  bloc.ordenFecha == false,
                                                'name_asc' =>
                                                  bloc.ordenNombre == true,
                                                'name_desc' =>
                                                  bloc.ordenNombre == false,
                                                'backorder_desc' =>
                                                  bloc.ordenBackorder == false,
                                                'backorder_asc' =>
                                                  bloc.ordenBackorder == true,
                                                'secuencia_asc' =>
                                                  bloc.ordenSecuencia == true,
                                                'secuencia_desc' =>
                                                  bloc.ordenSecuencia == false,
                                                _ => false,
                                              };
                                            }

                                            TextStyle getStyle(String key) {
                                              final isSelected =
                                                  isOptionActive(key);
                                              return TextStyle(
                                                fontSize: 13,
                                                fontWeight: isSelected
                                                    ? FontWeight.bold
                                                    : FontWeight.normal,
                                                color: isSelected
                                                    ? activeColor
                                                    : inactiveColor,
                                              );
                                            }

                                            Color getIconColor(String key) {
                                              final isSelected =
                                                  isOptionActive(key);
                                              return isSelected
                                                  ? activeColor
                                                  : Colors.grey;
                                            }

                                            return <PopupMenuEntry<String>>[
                                              const PopupMenuItem<String>(
                                                enabled: false,
                                                height: 30,
                                                child: Text(
                                                  'PRIORIDAD',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'priority_high',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.warning,
                                                      size: 16,
                                                      color: isOptionActive('priority_high')
                                                          ? Colors.red
                                                          : Colors.grey,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Alta primero',
                                                      style: getStyle(
                                                        'priority_high',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'priority_high')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'priority_normal',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.check_circle,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'priority_normal',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Normal primero',
                                                      style: getStyle(
                                                        'priority_normal',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'priority_normal')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuDivider(),
                                              const PopupMenuItem<String>(
                                                enabled: false,
                                                height: 30,
                                                child: Text(
                                                  'FECHA',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'date_asc',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .calendar_month_outlined,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'date_asc',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Más Antiguas',
                                                      style: getStyle(
                                                        'date_asc',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'date_asc')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'date_desc',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .calendar_month_outlined,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'date_desc',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Más Recientes',
                                                      style: getStyle(
                                                        'date_desc',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'date_desc')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuDivider(),
                                              const PopupMenuItem<String>(
                                                enabled: false,
                                                height: 30,
                                                child: Text(
                                                  'CONSECUTIVO',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'name_asc',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.arrow_upward,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'name_asc',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Consecutivo (A-Z)',
                                                      style: getStyle(
                                                        'name_asc',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'name_asc')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'name_desc',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.arrow_downward,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'name_desc',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Consecutivo (Z-A)',
                                                      style: getStyle(
                                                        'name_desc',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'name_desc')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuDivider(),
                                              const PopupMenuItem<String>(
                                                enabled: false,
                                                height: 30,
                                                child: Text(
                                                  'BACKORDER',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'backorder_desc',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.file_copy,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'backorder_desc',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Con Backorder primero',
                                                      style: getStyle(
                                                        'backorder_desc',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'backorder_desc')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'backorder_asc',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.file_copy_outlined,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'backorder_asc',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Sin Backorder primero',
                                                      style: getStyle(
                                                        'backorder_asc',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'backorder_asc')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuDivider(),
                                              const PopupMenuItem<String>(
                                                enabled: false,
                                                height: 30,
                                                child: Text(
                                                  'SECUENCIA WMS',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'secuencia_asc',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.format_list_numbered,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'secuencia_asc',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Menor secuencia primero',
                                                      style: getStyle(
                                                        'secuencia_asc',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'secuencia_asc')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'secuencia_desc',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.format_list_numbered_rtl,
                                                      size: 16,
                                                      color: getIconColor(
                                                        'secuencia_desc',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      'Mayor secuencia primero',
                                                      style: getStyle(
                                                        'secuencia_desc',
                                                      ),
                                                    ),
                                                    if (isOptionActive(
                                                        'secuencia_desc')) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: activeColor,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const PopupMenuDivider(),
                                              const PopupMenuItem<String>(
                                                enabled: false,
                                                height: 30,
                                                child: Text(
                                                  'PROPIETARIO',
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                              ),
                                              PopupMenuItem<String>(
                                                value: 'filter_propietario',
                                                height: 40,
                                                child: Row(
                                                  children: [
                                                    Icon(
                                                      Icons.person_search_outlined,
                                                      size: 16,
                                                      color: _selectedPropietario != null
                                                          ? Colors.amber
                                                          : Colors.grey,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      _selectedPropietario ?? 'Todos',
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight: _selectedPropietario != null
                                                            ? FontWeight.bold
                                                            : FontWeight.normal,
                                                        color: _selectedPropietario != null
                                                            ? Colors.amber[800]
                                                            : inactiveColor,
                                                      ),
                                                    ),
                                                    if (_selectedPropietario != null) ...[
                                                      const Spacer(),
                                                      const Icon(
                                                        Icons.check,
                                                        size: 15,
                                                        color: Colors.amber,
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              if (bloc.tieneFiltroActivo ||
                                                  _selectedPropietario !=
                                                      null) ...[
                                                const PopupMenuDivider(),
                                                const PopupMenuItem<String>(
                                                  value: 'clear_filters',
                                                  height: 40,
                                                  child: Row(
                                                    children: [
                                                      Icon(
                                                        Icons
                                                            .filter_alt_off_outlined,
                                                        size: 16,
                                                        color: Colors.redAccent,
                                                      ),
                                                      SizedBox(width: 8),
                                                      Text(
                                                        'Limpiar filtros',
                                                        style: TextStyle(
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color:
                                                              Colors.redAccent,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ];
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    Row(
                      children: [
                        DynamicSearchBar(
                          width: size.width * 0.8,
                          controller: bloc.searchPickController,
                          hintText: "Buscar pick o placa",
                          // watchdog: reabre el teclado si el IME del PDA
                          // (Zebra/Urovo/Chainway) lo cierra solo.
                          persistentKeyboard: true,
                          onSearchChanged: (value) {
                            bloc.add(SearchPickEvent(value, false));
                          },
                          onSearchCleared: () {
                            bloc.searchPickController.clear();
                            bloc.add(SearchPickEvent('', false));
                            Future.delayed(
                              const Duration(milliseconds: 100),
                              () {
                                FocusScope.of(
                                  context,
                                ).requestFocus(focusNodeBuscar);
                              },
                            );
                          },
                        ),
                        GestureDetector(
                          onTap: () async {
                            if (_isProcessing ||
                                context.read<PickingPickBloc>().state
                                    is PickingLoadingState) {
                              return;
                            }

                            setState(() => _isProcessing = true);

                            try {
                              FocusScope.of(context).unfocus();
                              var pickedDate =
                                  await DatePicker.showSimpleDatePicker(
                                    titleText: 'Seleccione una fecha',
                                    context,
                                    confirmText: 'Buscar',
                                    cancelText: 'Cancelar',
                                    // Mes anterior completo (desde el día 1) hasta hoy.
                                    firstDate: DateTime(
                                      DateTime.now().year,
                                      DateTime.now().month - 1,
                                      1,
                                    ),
                                    lastDate: DateTime.now(),
                                    dateFormat: "dd-MMMM-yyyy",
                                    locale: DateTimePickerLocale.es,
                                    looping: false,
                                  );

                              if (pickedDate != null) {
                                final formattedDate = DateFormat(
                                  'yyyy-MM-dd',
                                ).format(pickedDate);
                                context.read<PickingPickBloc>().add(
                                  LoadHistoryPickEvent(true, formattedDate),
                                );
                                goToScreen(
                                  context,
                                  'pick-done',
                                  arguments: [true],
                                );
                              }
                            } finally {
                              if (mounted) {
                                setState(() => _isProcessing = false);
                              }
                            }
                          },
                          child: const Card(
                            elevation: 3,
                            color: white,
                            child: Padding(
                              padding: EdgeInsets.all(8.0),
                              child: Icon(
                                Icons.calendar_month,
                                color: primaryColorApp,
                                size: 30,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                    ),
                    BarcodeScannerField(
                      controller: _controllerToDo,
                      focusNode: focusNodeBuscar,
                      onBarcodeScanned: (value, context) {
                        return validateBarcode(value, context);
                      },
                    ),
                    Expanded(
                      child:
                          listToShow.isNotEmpty
                          ? ListView.builder(
                              padding: EdgeInsets.only(
                                top: 10,
                                bottom: size.height * 0.15,
                              ),
                              physics: const AlwaysScrollableScrollPhysics(),
                              itemCount: listToShow.length +
                                  (bloc.secuencia.isNotEmpty || bloc.placa.isNotEmpty ? 1 : 0),
                              itemBuilder: (contextBuilder, index) {
                                // // Banner con secuencia y placa al inicio
                                // if ((bloc.secuencia.isNotEmpty || bloc.placa.isNotEmpty) && index == 0) {
                                //   return Padding(
                                //     padding: const EdgeInsets.symmetric(
                                //       horizontal: 10,
                                //       vertical: 5,
                                //     ),
                                //     child: Container(
                                //       padding: const EdgeInsets.all(12),
                                //       decoration: BoxDecoration(
                                //         color: const Color(0xFFF0F9FF),
                                //         borderRadius: BorderRadius.circular(8),
                                //         border: Border.all(
                                //           color: const Color(0xFF0EA5E9),
                                //         ),
                                //       ),
                                //       child: Column(
                                //         crossAxisAlignment:
                                //             CrossAxisAlignment.start,
                                //         children: [
                                //           if (bloc.secuencia.isNotEmpty)
                                //             Text(
                                //               'Secuencia WMS: ${bloc.secuencia}',
                                //               style: const TextStyle(
                                //                 fontSize: 12,
                                //                 color: Color(0xFF0369A1),
                                //                 fontWeight: FontWeight.w600,
                                //               ),
                                //             ),
                                //           if (bloc.placa.isNotEmpty)
                                //             Padding(
                                //               padding:
                                //                   const EdgeInsets.only(top: 4),
                                //               child: Text(
                                //                 'Placa WMS: ${bloc.placa}',
                                //                 style: const TextStyle(
                                //                   fontSize: 12,
                                //                   color: Color(0xFF0369A1),
                                //                   fontWeight: FontWeight.w600,
                                //                 ),
                                //               ),
                                //             ),
                                //         ],
                                //       ),
                                //     ),
                                //   );
                                // }

                                // Índice ajustado para picks
                                final pickIndex = (bloc.secuencia.isNotEmpty || bloc.placa.isNotEmpty)
                                    ? index - 1
                                    : index;
                                final batch = listToShow[pickIndex];
                                //convertimos la fecha

                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: GestureDetector(
                                    onTap: () => _handleTap(
                                      context,
                                      contextBuilder,
                                      batch,
                                    ),
                                    child: Card(
                                      color: batch.isSeparate == 1
                                          ? Colors.green[100]
                                          : batch.isSelected == 1
                                          ? primaryColorAppLigth
                                          : Colors.white,
                                      elevation: 3,
                                      child: ListTile(
                                        trailing: Icon(
                                          Icons.arrow_forward_ios,
                                          color: primaryColorApp,
                                        ),
                                        title: Text(
                                          batch.name ?? '',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: primaryColorApp,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        subtitle: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Text(
                                                    batch.zonaEntrega ?? '',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: black,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            Row(
                                              children: [
                                                Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Text(
                                                    "Operación: ",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: primaryColorApp,
                                                    ),
                                                  ),
                                                ),
                                                Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Text(
                                                    batch.pickingType
                                                        .toString(),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: black,
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (batch.observacion != null &&
                                                batch
                                                    .observacion!
                                                    .isNotEmpty) ...[
                                              Align(
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                  "Observación: ",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: primaryColorApp,
                                                  ),
                                                ),
                                              ),
                                              Align(
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                  batch.observacion.toString(),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: black,
                                                  ),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                            Align(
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
                                                    batch.propietario ?? "Sin propietario",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          batch.priority == '0'
                                                          ? black
                                                          : red,
                                                    ),
                                                  ),
                                                ],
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
                                                    batch.priority == '0'
                                                        ? 'Normal'
                                                        : 'Alta'
                                                              "",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          batch.priority == '0'
                                                          ? black
                                                          : red,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (batch.placaWms?.isNotEmpty ?? false)
                                            Align(
                                              alignment: Alignment.centerLeft,
                                              child: Row(
                                                children: [
                                                  Text(
                                                    'Placa vehiculo: ',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: primaryColorApp,
                                                    ),
                                                  ),
                                                  Text(
                                                    batch.placaWms ?? "Sin Placa",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                           black
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                             if (batch.secuenciaWms?.isNotEmpty ?? false)
                                            Align(
                                              alignment: Alignment.centerLeft,
                                              child: Row(
                                                children: [
                                                  Text(
                                                    'Secuencia de cargue: ',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: primaryColorApp,
                                                    ),
                                                  ),
                                                  Text(
                                                    batch.secuenciaWms ?? "Sin Secuencia",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                           black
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
                                                    batch.fechaCreacion != null
                                                        ? DateFormat(
                                                            'dd/MM/yyyy',
                                                          ).format(
                                                            DateTime.parse(
                                                              batch
                                                                  .fechaCreacion!,
                                                            ),
                                                          )
                                                        : "Sin fecha",
                                                    style: const TextStyle(
                                                      color: black,
                                                      fontSize: 12,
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
                                                  Expanded(
                                                    child: Text(
                                                      batch.proveedor == ""
                                                          ? "Sin contacto"
                                                          : batch.proveedor ??
                                                                '',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color:
                                                            batch.proveedor ==
                                                                ""
                                                            ? red
                                                            : black,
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
                                                    Icons.receipt,
                                                    color: primaryColorApp,
                                                    size: 15,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  const Text(
                                                    "Doc. Origen: ",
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
                                                      batch.origin.toString(),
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
                                            Visibility(
                                              visible: batch.backorderId != 0,
                                              child: Row(
                                                children: [
                                                  Align(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    child: Icon(
                                                      Icons.file_copy,
                                                      color: primaryColorApp,
                                                      size: 15,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    batch.backorderName ?? '',
                                                    style: TextStyle(
                                                      color: black,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold,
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
                                                      batch.numeroLineas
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
                                                      batch.numeroItems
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
                                                  Expanded(
                                                    child: Text(
                                                      batch.responsable == ""
                                                          ? "Sin responsable"
                                                          : batch.responsable ??
                                                                '',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color:
                                                            batch.responsable ==
                                                                ""
                                                            ? red
                                                            : black,
                                                      ),
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const Spacer(),
                                                  batch.startTimeTransfer != ""
                                                      ? GestureDetector(
                                                          onTap: () {
                                                            showDialog(
                                                              context: context,
                                                              builder:
                                                                  (
                                                                    context,
                                                                  ) => DialogInfo(
                                                                    title:
                                                                        'Tiempo de inicio',
                                                                    body:
                                                                        'Este Pick fue iniciado a las ${batch.startTimeTransfer}',
                                                                  ),
                                                            );
                                                          },
                                                          child: Icon(
                                                            Icons.timer_sharp,
                                                            color:
                                                                primaryColorApp,
                                                            size: 15,
                                                          ),
                                                        )
                                                      : const SizedBox(),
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
                            )
                          : const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(height: 10),
                                  Text(
                                    'No se encontraron resultados',
                                    style: TextStyle(fontSize: 18, color: grey),
                                  ),
                                  Text(
                                    'Intenta con otra búsqueda',
                                    style: TextStyle(fontSize: 14, color: grey),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),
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
