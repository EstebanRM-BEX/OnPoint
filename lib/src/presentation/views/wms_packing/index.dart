import 'package:wms_app/core/utils/apertura_documento.dart';
import 'package:wms_app/core/interfaces/i_vibration_service.dart';
import 'package:wms_app/core/interfaces/i_audio_service.dart';
import 'package:wms_app/injection_container.dart';
// ignore_for_file: unrelated_type_equality_checks, use_build_context_synchronously

import 'dart:ui';

import 'package:animated_notch_bottom_bar/animated_notch_bottom_bar/animated_notch_bottom_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/shared/widgets/custom_header_widget.dart';
import 'package:wms_app/features/user/presentation/widgets/dialog_info_widget.dart';
import 'package:wms_app/src/presentation/views/wms_packing/models/packing_response_model.dart';
import 'package:wms_app/src/presentation/views/wms_packing/presentation/packing-batch/bloc/wms_packing_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_packing/presentation/packing-batch/screens/widgets/others/dialog_start_packing_widget.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/dialog_loadingPorduct_widget.dart';
import 'package:wms_app/shared/widgets/barcode_scanner_widget.dart';
import 'package:wms_app/src/presentation/widgets/dynamic_SearchBar_widget.dart';
import 'package:wms_app/shared/utils/app_navigation.dart';

class WmsPackingScreen extends StatefulWidget {
  const WmsPackingScreen({super.key});

  @override
  State<WmsPackingScreen> createState() => _WmsPackingScreenState();
}

class _WmsPackingScreenState extends State<WmsPackingScreen> {

  NotchBottomBarController controller = NotchBottomBarController();

  final IAudioService _audioService = getIt<IAudioService>();
  final IVibrationService _vibrationService = getIt<IVibrationService>();
  final FocusNode focusNodeBuscar = FocusNode();
  final TextEditingController _controllerToDo = TextEditingController();
  bool _isProcessing = false;
  String? _selectedPropietario;
  String _currentSortKey = '';

  List<BatchPackingModel> _sortList(List<BatchPackingModel> list) {
    final sorted = List<BatchPackingModel>.from(list);
    switch (_currentSortKey) {
      case 'date_asc':
        sorted.sort((a, b) =>
            (a.scheduleddate?.toString() ?? '').compareTo(b.scheduleddate?.toString() ?? ''));
        break;
      case 'date_desc':
        sorted.sort((a, b) =>
            (b.scheduleddate?.toString() ?? '').compareTo(a.scheduleddate?.toString() ?? ''));
        break;
      case 'name_asc':
        sorted.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
        break;
      case 'name_desc':
        sorted.sort((a, b) => (b.name ?? '').compareTo(a.name ?? ''));
        break;
    }
    return sorted;
  }

  List<String> _getPropietarios(List<BatchPackingModel> batchs) {
    final set = <String>{};
    for (final b in batchs) {
      final prop = b.propietario;
      if (prop != null && prop.isNotEmpty) set.add(prop);
    }
    return set.toList()..sort();
  }

  void _showPropietarioFilter(List<BatchPackingModel> batchs) {
    final propietarios = _getPropietarios(batchs);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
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
        ),
      ),
    );
  }

  @override
  void initState() {
    controller.index = 0;
    super.initState();
    // Documento pedido desde el asistente: se abre con el mismo flujo del escaneo.
    AperturaDocumento.esperar(
      'packing_batch',
      listo: () => context.read<WmsPackingBloc>().listOfBatchs.isNotEmpty,
      abrir: (n) => validateBarcode(n, context),
      vivo: () => mounted,
    );
  }

  void validateBarcode(String value, BuildContext context) {
    final bloc = context.read<WmsPackingBloc>();
    final scan = value.trim().toLowerCase();

    _controllerToDo.clear();
    debugPrint('🔎 Scan barcode (batch picking): $scan');

    final listOfBatchs = bloc.listOfBatchs;

    void processBatch(BatchPackingModel batch) {
      try {
        _handleBatchTap(context, batch, context);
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
    final batchs = listOfBatchs.firstWhere(
      (b) =>
          b.name?.toLowerCase() == scan || b.zonaEntrega?.toLowerCase() == scan,
      orElse: () => BatchPackingModel(),
    );

    if (batchs.id != null) {
      debugPrint(
          '🔎 batch encontrado : ${batchs.id} ${batchs.name} - ${batchs.zonaEntrega}');
      processBatch(batchs);
      return;
    } else {
      _audioService.playErrorSound();
      _vibrationService.vibrate();
      Future.microtask(() => focusNodeBuscar.requestFocus());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Packing no encontrado en la lista')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return BlocConsumer<WmsPackingBloc, WmsPackingState>(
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
    }, builder: (context, state) {
      return Scaffold(
          backgroundColor: primaryColorApp,
          body: SafeArea(
            child: Container(
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 10),
              width: size.width * 1,
              child:

                  ///*listado de bacths
                  Column(
                children: [
                  CustomHeaderWidget(
                    title: 'PACKING',
                    onBack: () {
                      goHome(context);
                    },
                    onRefresh: () async {
                      if (_isProcessing ||
                          context.read<WmsPackingBloc>().state
                              is WmsPackingWMSLoading) {
                        return;
                      }

                      setState(() => _isProcessing = true);
                      try {
                        await DataBaseSqlite().delePacking('packing-batch');
                        context
                            .read<WmsPackingBloc>()
                            .add(LoadAllPackingEvent(true));
                      } finally {
                        if (mounted) {
                          setState(() => _isProcessing = false);
                        }
                      }
                    },
                    showCalendar: false,
                    popupMenu: PopupMenuButton<String>(
                      tooltip: 'Filtros y ordenamiento',
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const Icon(
                            Icons.more_vert,
                            color: Colors.white,
                            size: 24,
                          ),
                          if (_currentSortKey.isNotEmpty ||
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
                        if (value == 'filter_propietario') {
                          final all = context
                              .read<WmsPackingBloc>()
                              .listOfBatchsDB
                              .where((b) => b.isSeparate == 0 || b.isSeparate == null)
                              .toList();
                          _showPropietarioFilter(all);
                        } else {
                          setState(() => _currentSortKey = value);
                        }
                      },
                      itemBuilder: (BuildContext ctx) {
                        const Color activeColor = primaryColorApp;
                        const Color inactiveColor = Colors.black;

                        TextStyle getStyle(String key) {
                          final isSelected = _currentSortKey == key;
                          return TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            color: isSelected ? activeColor : inactiveColor,
                          );
                        }

                        Color getIconColor(String key) =>
                            _currentSortKey == key ? activeColor : Colors.grey;

                        Widget checkIfActive(String key) => _currentSortKey == key
                            ? const Icon(Icons.check, size: 15, color: activeColor)
                            : const SizedBox.shrink();

                        return <PopupMenuEntry<String>>[
                          const PopupMenuItem<String>(
                            enabled: false,
                            height: 30,
                            child: Text('FECHA',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.grey)),
                          ),
                          PopupMenuItem<String>(
                            value: 'date_asc',
                            height: 40,
                            child: Row(children: [
                              Icon(Icons.calendar_month_outlined, size: 16, color: getIconColor('date_asc')),
                              const SizedBox(width: 8),
                              Text('Más Antiguas', style: getStyle('date_asc')),
                              const Spacer(),
                              checkIfActive('date_asc'),
                            ]),
                          ),
                          PopupMenuItem<String>(
                            value: 'date_desc',
                            height: 40,
                            child: Row(children: [
                              Icon(Icons.calendar_month_outlined, size: 16, color: getIconColor('date_desc')),
                              const SizedBox(width: 8),
                              Text('Más Recientes', style: getStyle('date_desc')),
                              const Spacer(),
                              checkIfActive('date_desc'),
                            ]),
                          ),
                          const PopupMenuDivider(),
                          const PopupMenuItem<String>(
                            enabled: false,
                            height: 30,
                            child: Text('CONSECUTIVO',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.grey)),
                          ),
                          PopupMenuItem<String>(
                            value: 'name_asc',
                            height: 40,
                            child: Row(children: [
                              Icon(Icons.arrow_upward, size: 16, color: getIconColor('name_asc')),
                              const SizedBox(width: 8),
                              Text('Consecutivo (A-Z)', style: getStyle('name_asc')),
                              const Spacer(),
                              checkIfActive('name_asc'),
                            ]),
                          ),
                          PopupMenuItem<String>(
                            value: 'name_desc',
                            height: 40,
                            child: Row(children: [
                              Icon(Icons.arrow_downward, size: 16, color: getIconColor('name_desc')),
                              const SizedBox(width: 8),
                              Text('Consecutivo (Z-A)', style: getStyle('name_desc')),
                              const Spacer(),
                              checkIfActive('name_desc'),
                            ]),
                          ),
                          const PopupMenuDivider(),
                          const PopupMenuItem<String>(
                            enabled: false,
                            height: 30,
                            child: Text('PROPIETARIO',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: Colors.grey)),
                          ),
                          PopupMenuItem<String>(
                            value: 'filter_propietario',
                            height: 40,
                            child: Row(children: [
                              Icon(
                                Icons.person_search_outlined,
                                size: 16,
                                color: _selectedPropietario != null ? Colors.amber : Colors.grey,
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
                              const Spacer(),
                              if (_selectedPropietario != null)
                                const Icon(Icons.check, size: 15, color: Colors.amber),
                            ]),
                          ),
                        ];
                      },
                    ),
                  ),

                  //*barra de buscar

                  DynamicSearchBar(
                    // 1. CONTROLADOR Y FOCO
                    controller: context.read<WmsPackingBloc>().searchController,
                    hintText: "Buscar batch",

                    // 2. LÓGICA DE BÚSQUEDA (onChanged)
                    onSearchChanged: (value) {
                      // Integra directamente la lógica del BLoC
                      context.read<WmsPackingBloc>().add(
                          SearchBatchPackingEvent(value, controller.index));
                    },

                    // 3. LÓGICA DE LIMPIEZA (onSearchCleared)
                    onSearchCleared: () {
                      final packingBloc = context.read<WmsPackingBloc>();

                      // 1. Disparar el evento de búsqueda vacía y apagar el teclado
                      packingBloc
                          .add(SearchBatchPackingEvent('', controller.index));

                      // 2. Restaurar el foco después de un breve retraso (para asegurar la UI)
                      Future.delayed(const Duration(milliseconds: 100), () {
                        if (mounted) {
                          // Usamos mounted si estamos en un StatefulWidget
                          FocusScope.of(context).requestFocus(focusNodeBuscar);
                        }
                      });
                    },

                    // 4. LÓGICA DE ACTIVACIÓN DEL TECLADO (onTap)
                  ),

                  //*buscar por scan
                  BarcodeScannerField(
                    controller: _controllerToDo,
                    focusNode: focusNodeBuscar,
                    onBarcodeScanned: (value, context) {
                      return validateBarcode(value, context);
                    },
                  ),

                  //*listado de batchs
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final listToShow = _sortList(
                          context
                              .read<WmsPackingBloc>()
                              .listOfBatchsDB
                              .where((b) => b.isSeparate == 0 || b.isSeparate == null)
                              .where((b) {
                                if (_selectedPropietario == null) return true;
                                return b.propietario == _selectedPropietario;
                              })
                              .toList(),
                        );

                        return listToShow.isNotEmpty
                        ? ListView.builder(
                            padding: const EdgeInsets.only(top: 20, bottom: 20),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: listToShow.length,
                            itemBuilder: (contextBuilder, index) {
                              final batch = listToShow[index];

                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                child: GestureDetector(
                                  onTap: () async {
                                    _handleBatchTap(
                                        context, batch, contextBuilder);
                                  },
                                  child: Card(
                                    color: batch.isSeparate == 1
                                        ? Colors.green[100]
                                        : batch.isSelected == 1
                                            ? primaryColorAppLigth
                                            : Colors.white,
                                    elevation: 5,
                                    child: ListTile(
                                     
                                      leading: GestureDetector(
                                        onTap: () {
                                          context
                                              .read<WmsPackingBloc>()
                                              .add(LoadDocOriginsEvent(
                                                batch.id ?? 0,
                                              ));
                                          showDialog(
                                              context: context,
                                              builder: (context) =>
                                                  BackdropFilter(
                                                    filter: ImageFilter.blur(
                                                        sigmaX: 5, sigmaY: 5),
                                                    child: AlertDialog(
                                                      actionsAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      title: Center(
                                                          child: Text(
                                                        "Documentos de origen",
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: TextStyle(
                                                            color:
                                                                primaryColorApp,
                                                            fontSize: 20),
                                                      )),
                                                      content:
                                                          //lista de documentos
                                                          SizedBox(
                                                        height: 300,
                                                        width: size.width * 0.9,
                                                        // Se reconstruye cuando
                                                        // LoadDocOriginsEvent
                                                        // termina de leer la BD.
                                                        child: BlocBuilder<
                                                            WmsPackingBloc,
                                                            WmsPackingState>(
                                                          buildWhen: (_, s) => s
                                                              is LoadDocOriginsState,
                                                          builder: (context, _) =>
                                                              ListView.builder(
                                                          itemCount: context
                                                              .read<
                                                                  WmsPackingBloc>()
                                                              .listOfOrigins
                                                              .length,
                                                          itemBuilder:
                                                              (context, index) {
                                                            final origin = context
                                                                .read<
                                                                    WmsPackingBloc>()
                                                                .listOfOrigins[
                                                                    index];
                                                            return Card(
                                                              color: white,
                                                              elevation: 2,
                                                              child: Padding(
                                                                padding:
                                                                    const EdgeInsets
                                                                        .all(12),
                                                                child: Column(
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment
                                                                          .start,
                                                                  children: [
                                                                    Text(
                                                                      'Pedido: ${origin.name ?? 'Sin nombre'}',
                                                                      style: const TextStyle(
                                                                          fontSize:
                                                                              13,
                                                                          fontWeight:
                                                                              FontWeight
                                                                                  .bold,
                                                                          color:
                                                                              black),
                                                                    ),
                                                                    const SizedBox(
                                                                        height:
                                                                            8),
                                                                    if (origin
                                                                            .secuenciaWms !=
                                                                        null) ...[
                                                                      Row(
                                                                        children: [
                                                                          const Text(
                                                                            'Secuencia: ',
                                                                            style: TextStyle(
                                                                                fontSize:
                                                                                    12,
                                                                                color:
                                                                                    Colors.grey),
                                                                          ),
                                                                          Text(
                                                                            origin
                                                                                    .secuenciaWms ??
                                                                                '-',
                                                                            style: const TextStyle(
                                                                                fontSize:
                                                                                    12,
                                                                                fontWeight:
                                                                                    FontWeight
                                                                                        .w600,
                                                                                color:
                                                                                    black),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                      const SizedBox(
                                                                          height:
                                                                              4),
                                                                    ],
                                                                    if (origin
                                                                            .placaWms !=
                                                                        null) ...[
                                                                      Row(
                                                                        children: [
                                                                          const Text(
                                                                            'Placa: ',
                                                                            style: TextStyle(
                                                                                fontSize:
                                                                                    12,
                                                                                color:
                                                                                    Colors.grey),
                                                                          ),
                                                                          Text(
                                                                            origin
                                                                                    .placaWms ??
                                                                                '-',
                                                                            style: const TextStyle(
                                                                                fontSize:
                                                                                    12,
                                                                                fontWeight:
                                                                                    FontWeight
                                                                                        .w600,
                                                                                color:
                                                                                    black),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ],
                                                                    if (origin
                                                                            .consolidadoWms !=
                                                                        null) ...[
                                                                      const SizedBox(
                                                                          height:
                                                                              4),
                                                                      Row(
                                                                        children: [
                                                                          const Text(
                                                                            'Consolidado: ',
                                                                            style: TextStyle(
                                                                                fontSize:
                                                                                    12,
                                                                                color:
                                                                                    Colors.grey),
                                                                          ),
                                                                          Text(
                                                                            origin
                                                                                    .consolidadoWms ??
                                                                                '-',
                                                                            style: const TextStyle(
                                                                                fontSize:
                                                                                    12,
                                                                                fontWeight:
                                                                                    FontWeight
                                                                                        .w600,
                                                                                color:
                                                                                    black),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ],
                                                                  ],
                                                                ),
                                                              ),
                                                            );
                                                          },
                                                        ),
                                                        ),
                                                      ),
                                                      actions: [
                                                        ElevatedButton(
                                                            onPressed: () {
                                                              Navigator.pop(
                                                                  context);
                                                            },
                                                            style: ElevatedButton.styleFrom(
                                                                backgroundColor:
                                                                    primaryColorApp,
                                                                shape: RoundedRectangleBorder(
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                            10))),
                                                            child: const Text(
                                                              'Aceptar',
                                                              style: TextStyle(
                                                                  color: white),
                                                            ))
                                                      ],
                                                    ),
                                                  ));
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.all(5),
                                          decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(10),

                                              //sombras
                                              boxShadow: const [
                                                BoxShadow(
                                                    color: Colors.black12,
                                                    blurRadius: 5,
                                                    offset: Offset(0, 2))
                                              ]),
                                          child: Image.asset(
                                            "assets/icons/producto.png",
                                            color: primaryColorApp,
                                            width: 24,
                                          ),
                                        ),
                                      ),
                                      title: Row(
                                        children: [
                                          Text(batch.name ?? '',
                                              style: const TextStyle(
                                                  fontSize: 14)),
                                        ],
                                      ),
                                      subtitle: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.start,
                                        children: [
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(batch.zonaEntrega ?? '',
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: black)),
                                          ),
                                            Visibility(
                                                    visible: batch.manejoPropietario == 1 ||  batch.manejoPropietario == true,
                                                    child: Row(
                                                      children: [
                                                        const Align(
                                                          alignment: Alignment
                                                              .centerLeft,
                                                          child: Text(
                                                              "Propietario:",
                                                              style: TextStyle(
                                                                  fontSize: 12,
                                                                  color: primaryColorApp)),
                                                        ),
                                                        Text(
                                                            batch.propietario ?? "Sin propietario",
                                                            style: TextStyle(
                                                                fontSize: 12,
                                                                color: black)),
                                                       
                                                      ],
                                                    ),
                                                  ),
                                          Row(
                                            children: [
                                              const Align(
                                                alignment: Alignment.centerLeft,
                                                child: Text(
                                                    "Tipo de operación:",
                                                    style: TextStyle(
                                                        fontSize: 12,
                                                        color: grey)),
                                              ),
                                              const Spacer(),
                                              batch.startTimePack != ""
                                                  ? GestureDetector(
                                                      onTap: () {
                                                        showDialog(
                                                            context: context,
                                                            builder:
                                                                (context) =>
                                                                    DialogInfo(
                                                                      title:
                                                                          'Tiempo de inicio',
                                                                      body:
                                                                          'Este batch fue iniciado a las ${batch.startTimePack}',
                                                                    ));
                                                      },
                                                      child: Icon(
                                                        Icons.timer_sharp,
                                                        color: primaryColorApp,
                                                        size: 15,
                                                      ),
                                                    )
                                                  : const SizedBox(),
                                            ],
                                          ),
                                          Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              batch.pickingTypeId.toString(),
                                              style: TextStyle(
                                                  fontSize: 12,
                                                  color: primaryColorApp),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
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
                                                  batch.scheduleddate != null
                                                      ? DateFormat('dd/MM/yyyy')
                                                          .format(DateTime
                                                              .parse(batch
                                                                  .scheduleddate!))
                                                      : "Sin fecha",
                                                  style: const TextStyle(
                                                      fontSize: 12),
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
                                                  "Cantidad pedidos: ",
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      color: black),
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    batch.cantidadPedidos
                                                        .toString(),
                                                    style: TextStyle(
                                                        fontSize: 12,
                                                        color: primaryColorApp),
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
                                                    batch.userName == null ||
                                                            batch.userName == ""
                                                        ? "Sin responsable"
                                                        : batch.userName!,
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        color: black),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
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
                          )
                        : const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(height: 10),
                                Text('No se encontraron resultados',
                                    style:
                                        TextStyle(fontSize: 14, color: grey)),
                                Text('Intenta con otra búsqueda',
                                    style:
                                        TextStyle(fontSize: 12, color: grey)),
                              ],
                            ),
                          );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ));
    });
  }

  void goBatchInfo(BuildContext context, WmsPackingBloc batchBloc,
      BatchPackingModel batch) async {
    // mostramos un dialogo de carga y despues
    showDialog(
      context: context,
      barrierDismissible:
          false, // No permitir que el usuario cierre el diálogo manualmente
      builder: (_) => const DialogLoading(
        message: 'Cargando interfaz...',
      ),
    );

    await Future.delayed(const Duration(seconds: 1));
    Navigator.pop(context);

    Navigator.pushReplacementNamed(
      context,
      'packing-list',
      arguments: [batch],
    );
  }

  void _handleBatchTap(
      BuildContext context, dynamic batch, BuildContext contextBuilder) async {
    if (_isProcessing) return;

    setState(() => _isProcessing = true);

    try {
      debugPrint('Batch seleccionado: ${batch.toMap()}');
      context.read<WmsPackingBloc>().add(LoadConfigurationsUserPack());

      if (batch.startTimePack != "") {
        context.read<WmsPackingBloc>().add(LoadAllPedidosFromBatchEvent(
              batch.id ?? 0,
            ));
        goBatchInfo(contextBuilder, context.read<WmsPackingBloc>(), batch);
      } else {
        showDialog(
          context: context,
          barrierDismissible:
              false, // No permitir que el usuario cierre el diálogo manualmente
          builder: (context) => DialogStartPackingWidget(
            onAccepted: () async {
              // Disparar eventos de BatchBloc
              context.read<WmsPackingBloc>().add(LoadAllPedidosFromBatchEvent(
                    batch.id ?? 0,
                  ));
              // viajamos a la vista de detalles del batch con sus pedidos

              context
                  .read<WmsPackingBloc>()
                  .add(StartTimePack(batch.id ?? 0, DateTime.now()));

              Navigator.pop(context);

              goBatchInfo(contextBuilder, context.read<WmsPackingBloc>(), batch);
            },
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }
}
