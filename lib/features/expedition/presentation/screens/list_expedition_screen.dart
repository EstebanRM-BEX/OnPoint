import 'package:wms_app/core/utils/apertura_documento.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/interfaces/i_audio_service.dart';
import 'package:wms_app/core/interfaces/i_vibration_service.dart';
import 'package:wms_app/core/routes/app_router.dart';
import 'package:wms_app/features/expedition/data/services/expedition_sync_coordinator.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_pedido.dart';
import 'package:wms_app/features/expedition/presentation/bloc/assignment/expedicion_assignment_bloc.dart';
import 'package:wms_app/features/expedition/presentation/bloc/list/expedition_list_bloc.dart';
import 'package:wms_app/features/expedition/presentation/widgets/dialog_asignar_expedicion_widget.dart';
import 'package:wms_app/features/expedition/presentation/widgets/expedicion_card_widget.dart';
import 'package:wms_app/features/expedition/presentation/widgets/expedicion_propietario_filter_sheet.dart';
import 'package:wms_app/features/expedition/presentation/widgets/expedicion_sort_menu_widget.dart';
import 'package:wms_app/features/user/presentation/bloc/user_bloc.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/shared/widgets/barcode_scanner_widget.dart';
import 'package:wms_app/shared/widgets/loading_dialog_mixin.dart';
import 'package:wms_app/src/presentation/widgets/dialog_error_widget.dart';
import 'package:wms_app/features/picking_cluster/presentation/screens/picking_cluster/widgets/cluster_search_dock.dart';
import 'package:wms_app/features/picking_cluster/presentation/widgets/cluster_palette.dart';
import 'package:wms_app/features/expedition/presentation/widgets/expedicion_list_header_widget.dart';
import 'package:wms_app/shared/utils/app_navigation.dart';

class ListExpeditionScreen extends StatefulWidget {
  const ListExpeditionScreen({super.key});

  @override
  State<ListExpeditionScreen> createState() => _ListExpeditionScreenState();
}

class _ListExpeditionScreenState extends State<ListExpeditionScreen>
    with LoadingDialogMixin {
  final IAudioService _audioService = getIt<IAudioService>();
  final IVibrationService _vibrationService = getIt<IVibrationService>();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _scanController = TextEditingController();
  final FocusNode _scanFocusNode = FocusNode();
  String? _selectedPropietario;
  StreamSubscription<void>? _syncedSub;

  @override
  void initState() {
    super.initState();
    // Documento pedido desde el asistente: se abre con el mismo flujo del escaneo.
    AperturaDocumento.esperar(
      'expedicion',
      listo: () => context.read<ExpedicionListBloc>().todasLasExpediciones.isNotEmpty,
      abrir: (n) => _handleScan(n, context),
      vivo: () => mounted,
    );
    context.read<ExpedicionListBloc>().add(
      const FetchExpedicionesFromDbEvent(),
    );

    // Al sincronizar validaciones offline, relee la lista desde SQLite para
    // reflejar el estado actualizado de las expediciones preservadas.
    _syncedSub = getIt<ExpeditionSyncCoordinator>().onSynced.listen((_) {
      if (!mounted) return;
      context.read<ExpedicionListBloc>().add(
        const FetchExpedicionesFromDbEvent(),
      );
    });
    // Los permisos (hide_validate_expedition, hide_validate_item_expedition,
    // etc.) viven en tbl_configurations, pero esa tabla solo se llena cuando
    // el usuario entra manualmente a "información del usuario" en Home — acá
    // forzamos la carga (fetch remoto + persistencia local) para que ya
    // estén disponibles al entrar al detalle/scan de una expedición.
    context.read<UserBloc>().add(LoadUserInfoEvent());
  }

  @override
  void dispose() {
    _syncedSub?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scanController.dispose();
    _scanFocusNode.dispose();
    super.dispose();
  }

  /// Escanear el código de la expedición (nombre, ej. "25/OUT/-00020") o de
  /// su documento origen entra directo, como si se hubiera tocado la card
  /// (asignación/detalle según corresponda) — matchea contra la lista
  /// completa, no la filtrada por el buscador de texto.
  void _handleScan(String value, BuildContext context) {
    final scan = value.trim().toLowerCase();
    if (scan.isEmpty) return;

    final bloc = context.read<ExpedicionListBloc>();
    for (final expedicion in bloc.todasLasExpediciones) {
      final nombre = expedicion.nombre?.toLowerCase() ?? '';
      final documentoOrigen = expedicion.documentoOrigen?.toLowerCase() ?? '';
      if (nombre == scan || documentoOrigen == scan) {
        _handleExpedicionTap(context, expedicion);
        return;
      }
    }

    _showScanError();
  }

  void _showScanError() {
    _audioService.playErrorSound();
    _vibrationService.vibrate();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Expedición no encontrada en la lista')),
    );
  }

  void _handleExpedicionTap(BuildContext context, ExpedicionPedido expedicion) {
    final expeditionId = expedicion.expeditionId;
    if (expeditionId == null) return;

    final sinResponsable =
        expedicion.responsableId == null || expedicion.responsableId == 0;

    if (!sinResponsable) {
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.expeditionDetail,
        arguments: [expeditionId, context.read<ExpedicionListBloc>()],
      );
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => DialogAsignarExpedicionWidget(
        onCancel: () => Navigator.pop(dialogContext),
        onAccepted: () {
          Navigator.pop(dialogContext);
          context.read<ExpedicionAssignmentBloc>().add(
            AsignarResponsableEvent(expeditionId),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ExpedicionListBloc>();

    return MultiBlocListener(
      listeners: [
        BlocListener<ExpedicionAssignmentBloc, ExpedicionAssignmentState>(
          listener: (context, state) {
            if (state is ExpedicionAssignmentLoading) {
              showLoadingDialog('Asignando responsable...');
            }
            if (state is ExpedicionAssignmentSuccess) {
              hideLoadingDialog();
              context.read<ExpedicionListBloc>().add(
                const FetchExpedicionesFromDbEvent(),
              );
              Navigator.pushReplacementNamed(
                context,
                AppRoutes.expeditionDetail,
                arguments: [
                  state.pedido.expeditionId,
                  context.read<ExpedicionListBloc>(),
                ],
              );
            }
            if (state is ExpedicionAssignmentError) {
              hideLoadingDialog();
              Get.snackbar(
                'Error',
                state.message,
                backgroundColor: white,
                colorText: red,
                snackPosition: SnackPosition.TOP,
              );
            }
          },
        ),
      ],
      child: PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: ClusterPalette.surface,
          body: Column(
            children: [
              BlocBuilder<ExpedicionListBloc, ExpedicionListState>(
                builder: (context, state) {
                  final expediciones = state is ExpedicionesLoaded
                      ? state.expediciones
                      : <ExpedicionPedido>[];
                  return ExpedicionListHeaderWidget(
                    onBack: () =>
                        goHome(context),
                    onRefresh: () => bloc.add(
                      const FetchExpedicionesEvent(isLoadinDialog: true),
                    ),
                    onPropietarioActivoTap: _selectedPropietario != null
                        ? () => setState(() => _selectedPropietario = null)
                        : null,
                    menu: ExpedicionSortMenuWidget(
                      ordenSecuencia: bloc.ordenSecuencia,
                      ordenFecha: bloc.ordenFecha,
                      ordenNombre: bloc.ordenNombre,
                      ordenCliente: bloc.ordenCliente,
                      selectedPropietario: _selectedPropietario,
                      tieneFiltroActivo:
                          bloc.tieneFiltroActivo || _selectedPropietario != null,
                      onSort: (field, ascending) =>
                          bloc.add(SortExpedicionListEvent(field, ascending)),
                      onFilterPropietario: () =>
                          showExpedicionPropietarioFilterSheet(
                            context,
                            expediciones: expediciones,
                            selected: _selectedPropietario,
                            onSelected: (value) =>
                                setState(() => _selectedPropietario = value),
                          ),
                      onClearFilters: () {
                        bloc.add(
                          const ResetSortAndFiltersExpedicionListEvent(),
                        );
                        setState(() => _selectedPropietario = null);
                      },
                    ),
                  );
                },
              ),
              ClusterSearchDock(
                controller: _searchController,
                searchFocusNode: _searchFocusNode,
                scannerFocusNode: _scanFocusNode,
                hintText: 'Buscar expedición o placa...',
                scanner: BarcodeScannerField(
                  controller: _scanController,
                  focusNode: _scanFocusNode,
                  clearOnScan: true,
                  refocusOnScan: true,
                  onBarcodeScanned: (value, context) =>
                      _handleScan(value, context),
                ),
                onChanged: (value) => bloc.add(SearchExpedicionEvent(value)),
                onCleared: () {
                  _searchController.clear();
                  bloc.add(const SearchExpedicionEvent(''));
                  // Igual que Pick Cluster: al limpiar, el foco vuelve al
                  // lector para seguir escaneando.
                  _scanFocusNode.requestFocus();
                },
                onActivateScanner: () => _scanFocusNode.requestFocus(),
              ),
              Expanded(
                child: BlocConsumer<ExpedicionListBloc, ExpedicionListState>(
                  listenWhen: (previous, current) =>
                      current is NeedUpdateVersionExpedicionState ||
                      current is ExpedicionListError,
                  listener: (context, state) {
                    if (state is NeedUpdateVersionExpedicionState) {
                      Get.snackbar(
                        'Actualización disponible',
                        'Hay una nueva versión de la app disponible',
                        backgroundColor: white,
                        colorText: primaryColorApp,
                        snackPosition: SnackPosition.TOP,
                      );
                    }
                    if (state is ExpedicionListError) {
                      showScrollableErrorDialog(state.message);
                    }
                  },
                  buildWhen: (previous, current) =>
                      current is ExpedicionesLoaded ||
                      current is ExpedicionListLoading ||
                      current is ExpedicionListDbLoading ||
                      current is ExpedicionListError,
                  builder: (context, state) {
                    if (state is ExpedicionListLoading ||
                        state is ExpedicionListDbLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (state is ExpedicionListError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: red,
                                size: 40,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'No se pudieron cargar las expediciones.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: grey, fontSize: 14),
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton(
                                onPressed: () => bloc.add(
                                  const FetchExpedicionesFromDbEvent(),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColorApp,
                                ),
                                child: const Text(
                                  'Reintentar',
                                  style: TextStyle(color: white),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final expediciones = state is ExpedicionesLoaded
                        ? state.expediciones
                        : <ExpedicionPedido>[];

                    final secuencia = state is ExpedicionesLoaded
                        ? state.secuencia
                        : '';

                    final placa = state is ExpedicionesLoaded
                        ? state.placa
                        : '';

                    final mostrarBanner =
                        (secuencia.isNotEmpty || placa.isNotEmpty);

                    final listToShow = expediciones
                        .where(
                          (e) =>
                              e.isTerminated != true &&
                              (_selectedPropietario == null ||
                                  e.propietario == _selectedPropietario),
                        )
                        .toList();

                    if (listToShow.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (mostrarBanner)
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 16),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF0F9FF),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFF0EA5E9),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (secuencia.isNotEmpty)
                                        Text(
                                          'Secuencia de cargue: $secuencia',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Color(0xFF0369A1),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      if (placa.isNotEmpty)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Text(
                                            'Placa vehiculo: $placa',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF0369A1),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              const Text(
                                'No se encontraron resultados.\nIntenta con otra búsqueda.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: grey, fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: listToShow.length + (mostrarBanner ? 1 : 0),
                      itemBuilder: (context, index) {
                        // Banner al inicio si hay datos
                        if (mostrarBanner && index == 0) {
                          return Container(
                            margin: const EdgeInsets.fromLTRB(10, 5, 10, 5),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F9FF),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF0EA5E9),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (secuencia.isNotEmpty)
                                  Text(
                                    'Secuencia de cargue: $secuencia',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF0369A1),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                if (placa.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'Placa vehiculo: $placa',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF0369A1),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        }

                        // Índice ajustado para expediciones
                        final expedicionIndex =
                            mostrarBanner ? index - 1 : index;
                        final expedicion = listToShow[expedicionIndex];
                        return InkWell(
                          onTap: () =>
                              _handleExpedicionTap(context, expedicion),
                          child: ExpedicionCardWidget(expedicion: expedicion),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
