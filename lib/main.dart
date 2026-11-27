// ignore_for_file: use_build_context_synchronously, depend_on_referenced_packages, avoid_print

import 'dart:io';
import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:wms_app/features/picking_cluster/presentation/bloc/cluster_picking/cluster_picking_bloc.dart';
import 'package:wms_app/features/picking_cluster/presentation/bloc/lote_producto/lote_producto_bloc.dart';
import 'package:wms_app/features/picking_cluster/presentation/bloc/picking_cluster_list/picking_cluster_list_bloc.dart';
import 'package:wms_app/features/picking_cluster/presentation/bloc/detail_cluster/detail_cluster_bloc.dart';
import 'package:wms_app/features/picking_cluster/presentation/bloc/validate_cluster/validate_cluster_bloc.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/get_picking_cluster_data.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/get_local_picking_cluster_data.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/assign_batch_zonas_use_case.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/release_batch_zonas_use_case.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/start_time_pick_use_case.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/view_product_image_usecase.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/validate_pedido_usecase.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/set_cluster_batch_pedido_field_use_case.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/get_pending_send_products_use_case.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/send_product_odoo_use_case.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/set_cluster_batch_product_field_use_case.dart';
import 'package:wms_app/features/picking_cluster/domain/usecases/end_time_pick_use_case.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/firebase_options.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/routes/app_router.dart';
import 'package:wms_app/core/routes/empty_stack_guard.dart';
import 'package:wms_app/src/api/api_request_service.dart';
import 'package:wms_app/src/api/http_response_handler.dart';
import 'package:wms_app/core/services/preload_status.dart';
import 'package:wms_app/core/services/productos_sync_service.dart';
import 'package:wms_app/core/services/session_manager.dart';
import 'package:wms_app/core/services/terceros_download_service.dart';
import 'package:wms_app/core/utils/performance/jank_monitor.dart';
import 'package:wms_app/core/utils/widgets/app_restart_widget.dart';
import 'package:wms_app/core/utils/widgets/error_widget.dart';
import 'package:wms_app/src/presentation/views/conteo/screens/bloc/conteo_bloc.dart';
import 'package:wms_app/features/home/presentation/bloc/home_bloc.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/batchs/bloc/recepcion_batch_bloc.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/individual/screens/bloc/recepcion_bloc.dart';
import 'package:wms_app/src/presentation/views/transferencias/modules/transfer-interna/bloc/transferencia_bloc.dart';
import 'package:wms_app/features/user/presentation/bloc/user_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_packing/presentation/packing-batch/bloc/wms_packing_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_picking/bloc/wms_picking_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/blocs/batch_bloc/batch_bloc.dart';
import 'package:wms_app/src/presentation/views/wms_picking/modules/Pick/bloc/picking_pick_bloc.dart';
import 'package:wms_app/src/presentation/widgets/session_timeout_manager_widget.dart';
import 'package:wms_app/src/presentation/widgets/network_quality_overlay.dart';
import 'package:wms_app/src/presentation/providers/network_overlay/network_overlay_cubit.dart';
import 'package:wms_app/core/services/interfaces/i_websocket_service.dart';
import 'package:wms_app/features/expedition/data/services/expedition_sync_coordinator.dart';
import 'package:wms_app/features/queue/queue.dart';
import 'package:wms_app/features/inventario/inventario_injection.dart';
import 'package:wms_app/features/expedition/expedition_injection.dart';
import 'package:wms_app/features/websocket/presentation/bloc/websocket_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/core/utils/diagnostics/bloc_registry.dart';
import 'package:wms_app/core/utils/diagnostics/build_info.dart';
import 'package:wms_app/features/app_inspector/presentation/widgets/app_inspector_overlay.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:wms_app/presentation/global/blocs/network/connection_status_cubit.dart';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/core/utils/diagnostics/crash_filters.dart';
import 'package:wms_app/core/utils/diagnostics/exit_diagnostics.dart';
import 'package:wms_app/core/utils/diagnostics/route_stack_tracker.dart';
// Chat global desactivado en desarrollo.
// import 'package:wms_app/features/chat/presentation/widgets/global_chat_overlay.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final ApiRequestService apiRequestService = ApiRequestService();

class MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      // Tope del caché de imágenes decodificadas: el defecto de Flutter es
      // 100 MB / 1000 imágenes, demasiado para PDAs de 2 a 4 GB donde la app
      // ya llegó a ser matada por memoria (low memory killer).
      PaintingBinding.instance.imageCache
        ..maximumSizeBytes = 40 << 20
        ..maximumSize = 60;
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      // Commit exacto del APK: varias compilaciones pueden compartir versión.
      unawaited(
        FirebaseCrashlytics.instance.setCustomKey('git_sha', BuildInfo.gitSha),
      );

      // Configuración de errores de Flutter hacia Crashlytics
      FlutterError.onError = (FlutterErrorDetails details) {
        // Toque fallido en la rueda de fecha (flutter_holo_date_picker): no
        // rompe la app, no se cuenta como bloqueo.
        if (isBenignDatePickerTapError(details)) {
          FirebaseCrashlytics.instance.recordFlutterError(details);
          return;
        }
        FirebaseCrashlytics.instance.recordFlutterFatalError(details);
      };

      // En debug los tiempos no son representativos (JIT): no ensuciar la
      // consola de Performance.
      await FirebasePerformance.instance
          .setPerformanceCollectionEnabled(!kDebugMode);

      // Configuración de pantalla roja de error (Opcional)
      ErrorWidget.builder = (FlutterErrorDetails details) => ErrorMessageWidget(
        title: 'Algo salió mal',
        message: 'No se pudo cargar la información...',
        buttonText: 'Cerrar la app',
        onPressed: () async {
          await ExitDiagnostics.markIntentionalExit();
          exit(0);
        },
      );

      // Initialize Dependency Injection
      await configureDependencies();

      apiRequestService.initialize(
        unencodePath: '/api',
        httpHandler: HttpResponseHandler(),
      );

      // Initialize Queue System
      // Pequeño delay para asegurar que NetworkInfo esté completamente inicializado
      await Future.delayed(const Duration(milliseconds: 100));
      try {
        final queueSyncService = getIt<QueueSyncService>();
        await queueSyncService.start();
        setupInventarioQueueHandlers();
        setupExpeditionQueueHandlers();
      } catch (e) {
        // Log pero no rompe la app si Queue falla (es un módulo no crítico)
        debugPrint('⚠️ Error inicializando Queue: $e');
      }

      // Registro de Blocs vivos/cerrados para el Inspector (Configuración).
      Bloc.observer = AppBlocObserver.instance;

      runApp(AppRestart(child: const MyApp()));

      // Traza de fluidez por pantalla en Firebase Performance (frames lentos
      // y congelados), con la pantalla actual vía JankRouteObserver
      // (navigatorObservers de GetMaterialApp, abajo). No corre en debug.
      // Para separar los frames lentos que coinciden con una descarga de
      // datos (docs/plan_performance_pantallas.md, fase 0).
      JankMonitor().sincronizando = () =>
          PreloadStatus.instance.hayPendientes ||
          ProductosSyncService.instance.isLoading ||
          TercerosDownloadService.isRunning;
      JankMonitor().start();

      // Diagnóstico de cierres que Crashlytics no ve (OOM, kill del sistema,
      // ANR): motivo de salida de Android y cierre en primer plano.
      unawaited(ExitDiagnostics.start());

      // WebSocket en background: no debe bloquear el primer frame.
      // connect() ya retorna solo si no hay sesión activa.
      unawaited(getIt<IWebSocketService>().connect());

      // Instancia el coordinator de expedición (empieza a escuchar la red) e
      // intenta enviar validaciones offline pendientes al arrancar. Background.
      getIt<ExpeditionSyncCoordinator>().requestSync();
    },
    (error, stack) {
      // Zona de captura de errores globales. Los de red no cierran la app:
      // se registran como no fatales (ver isNetworkError).
      FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        fatal: !isNetworkError(error),
      );
    },
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    void logOut() async {
      debugPrint("⏱️ Sesión expirada por inactividad.");
      // Expiración automática: no borrar packing (productos "Preparado").
      await SessionManager.closeSession(keepPackingData: true);
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => NetworkOverlayCubit()),
        BlocProvider(create: (_) => getIt<ConnectionStatusCubit>()),
        BlocProvider(create: (_) => getIt<UserBloc>()),
        BlocProvider(create: (_) => RecepcionBloc()),
        BlocProvider(create: (_) => TransferenciaBloc()),
        BlocProvider(create: (_) => getIt<HomeBloc>()),
        // LoginBloc ya NO se provee acá — vive escopeado a la ruta 'auth' en
        // app_router.dart.
        BlocProvider(create: (_) => WMSPickingBloc()),
        BlocProvider(create: (_) => BatchBloc()),
        BlocProvider(create: (_) => WmsPackingBloc()),
        // InfoRapidaBloc/TransferInfoBloc ya NO se proveen acá — viven
        // escopeados a sus propias rutas en app_router.dart (ver comentario
        // en la sección "todo info rapida").
        // InventarioBloc ya NO se provee acá — lo abre el diálogo del Home y
        // viaja como argumento por las rutas del módulo (InventarioScope).
        BlocProvider(create: (_) => PickingPickBloc()),
        BlocProvider(create: (_) => RecepcionBatchBloc()),
        // DevolucionesBloc ya NO se provee acá — lo crea el diálogo del Home
        // y viaja como argumento por las rutas de devoluciones.
        BlocProvider(create: (_) => ConteoBloc()),
        // CreateTransferBloc ya NO se provee acá — vive escopeado a las
        // rutas 'create-transfer'/'detail-create-transfer'/
        // 'search-product-create-transfer'/'search-location-create-transfer'/
        // 'search-lote-create-transfer' en app_router.dart.
        // PackingConsolidateBloc ya NO se provee acá — lo comparten las rutas del
        // flujo (PackingConsolidateScope) y se cierra al salir.
        // EnterpriseBloc ya NO se provee acá — vive escopeado a la ruta
        // 'enterprice' en app_router.dart.
        BlocProvider(create: (_) => getIt<ClusterPickingBloc>()),
        BlocProvider(
          create: (context) => PickingClusterListBloc(
            clusterPickingBloc: context.read<ClusterPickingBloc>(),
            getPickingClusterData: getIt<GetPickingClusterData>(),
            getLocalPickingClusterData: getIt<GetLocalPickingClusterData>(),
            startTimePickUseCase: getIt<StartTimePickUseCase>(),
            assignBatchZonasUseCase: getIt<AssignBatchZonasUseCase>(),
          ),
        ),
        BlocProvider(
          create: (_) => DetailClusterBloc(
            viewProductImageUseCase: getIt<ViewProductImageUseCase>(),
            releaseBatchZonasUseCase: getIt<ReleaseBatchZonasUseCase>(),
          ),
        ),
        BlocProvider(
          create: (context) => ValidateClusterBloc(
            clusterPickingBloc: context.read<ClusterPickingBloc>(),
            validatePedidoUseCase: getIt<ValidatePedidoUseCase>(),
            setClusterBatchPedidoFieldUseCase:
                getIt<SetClusterBatchPedidoFieldUseCase>(),
            getPendingSendProductsUseCase:
                getIt<GetPendingSendProductsUseCase>(),
            sendProductOdooUseCase: getIt<SendProductOdooUseCase>(),
            setClusterBatchProductFieldUseCase:
                getIt<SetClusterBatchProductFieldUseCase>(),
            endTimePickUseCase: getIt<EndTimePickUseCase>(),
            networkInfo: getIt<NetworkInfo>(),
          ),
        ),
        BlocProvider(create: (_) => getIt<LoteProductoBloc>()),
        // PrintLabelsBloc ya NO se provee acá — vive escopeado a sus propias
        // rutas en app_router.dart (print-labels/-products/-locations).
        BlocProvider(create: (_) => getIt<WebSocketBloc>()),
        // Los blocs de Expedición (List/Assignment/Detail/Scan/Confirm),
        // Recepción Multiusuario y Transferencia Multiusuario
        // (List/Lote/LocationDest/Pool/MyClaims/Scan de cada uno) ya NO se
        // proveen acá — viven escopeados a sus propias rutas en
        // app_router.dart, se crean al entrar al módulo y se liberan solos
        // al salir (ver AppRoutes.routes).
      ],
      child: GetMaterialApp(
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        initialRoute: AppRoutes.checkout,
        routes: AppRoutes.routes,
        navigatorObservers: [
          JankRouteObserver(),
          RouteStackTracker.instance,
          // Nunca dejar el Navigator sin pantalla (negro): monta Home.
          EmptyStackGuard(),
        ],
        supportedLocales: const [Locale('es', 'ES')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          scaffoldBackgroundColor: Colors.grey[300],
          appBarTheme: AppBarTheme(elevation: 0, color: primaryColorApp),
          colorScheme: ColorScheme.light(
            primary: primaryColorApp,
            secondary: primaryColorApp,
          ),
        ),
        builder: (context, navigator) {
          return SessionTimeoutManager(
            duration: const Duration(hours: 12),
            navigatorKey: navigatorKey,
            onSessionExpired: logOut,
            // Chat global desactivado en desarrollo. Para reactivarlo, envolver
            // de nuevo el navigator con GlobalChatOverlay.
            child: AppInspectorOverlay(
              navigatorKey: navigatorKey,
              child: NetworkQualityOverlay(
                child: navigator ?? const SizedBox.shrink(),
              ),
            ),
          );
        },
      ),
    );
  }
}
