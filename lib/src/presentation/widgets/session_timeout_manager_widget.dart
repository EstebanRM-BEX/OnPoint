import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:wms_app/src/presentation/views/wms_picking/modules/Batchs/screens/widgets/others/dialog_loadingPorduct_widget.dart';
import 'package:wms_app/core/routes/empty_stack_guard.dart';
import 'package:wms_app/core/utils/diagnostics/session_telemetry.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/core/services/interfaces/i_websocket_service.dart';
import 'package:wms_app/injection_container.dart';

class SessionTimeoutManager extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final VoidCallback onSessionExpired;

  /// Para verificar al volver de background que haya una pantalla montada.
  final GlobalKey<NavigatorState>? navigatorKey;

  const SessionTimeoutManager({
    super.key,
    required this.child,
    required this.onSessionExpired,
    this.navigatorKey,
    this.duration = const Duration(minutes: 5), // Configurar tiempo aquí
  });

  @override
  State<SessionTimeoutManager> createState() => _SessionTimeoutManagerState();
}

class _SessionTimeoutManagerState extends State<SessionTimeoutManager>
    with WidgetsBindingObserver {
  Timer? _timer;
  DateTime? _lastTimePaused;
  bool _isChecking = false;
  String _loadingMessage = "Validando sesión...";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKeyEvent);
    // Intentamos iniciar el timer (él mismo validará si hay sesión)
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime _lastKeyActivity = DateTime.fromMillisecondsSinceEpoch(0);

  /// El escáner físico (keyboard-wedge) y las teclas de la PDA entran como
  /// eventos de teclado, no de toque: el timer de inactividad solo se
  /// reiniciaba con toques, así que un operario escaneando 4 h sin tocar la
  /// pantalla era deslogueado en pleno trabajo. Se limita a 1 reinicio cada
  /// 30 s para no escribir en disco por cada tecla.
  bool _onKeyEvent(KeyEvent event) {
    final now = DateTime.now();
    if (now.difference(_lastKeyActivity) > const Duration(seconds: 30)) {
      _lastKeyActivity = now;
      _resetTimer();
    }
    return false; // no consume la tecla
  }

  // ------------------------------------------------------------------------
  // CICLO DE VIDA (SEGUNDO PLANO)
  // ------------------------------------------------------------------------
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // Solo `paused` cuenta como segundo plano. `inactive` en los PDA (Zebra,
    // Urovo) salta a cada rato —diálogos del sistema, DataWedge, la barra en
    // modo inmersivo— y cada inactive→resumed tapaba la app con el overlay
    // "Validando inactividad..." (el parpadeo que veían los operarios).
    if (state == AppLifecycleState.paused) {
      // Solo guardamos la hora de pausa si NO la hemos guardado ya
      if (_lastTimePaused == null) {
        _lastTimePaused = DateTime.now();
        _timer?.cancel();
      }
    } else if (state == AppLifecycleState.resumed) {
      // Si el stack quedó vacío mientras estaba en background, la app volvía
      // a una pantalla negra con solo el overlay de validación encima.
      EmptyStackGuard.ensureScreen(
        widget.navigatorKey?.currentState,
        reason: 'resume',
      );
      _handleResume();
    }
  }

  /// Maneja el regreso de la app a primer plano
  Future<void> _handleResume() async {
    // Volvió de un `inactive` sin pasar a segundo plano: nada que validar.
    if (_lastTimePaused == null) return;

    // 1. Si no está logueado, no hacemos nada
    bool isLoggedIn = await PrefUtils.getIsLoggedIn();
    if (!isLoggedIn) {
      _lastTimePaused = null;
      return;
    }

    // 2. Mostramos "Validando..." inmediatamente
    if (mounted) {
      setState(() {
        _loadingMessage = "Validando inactividad...";
        _isChecking = true;
      });
    }

    // 3. Pequeño delay para evitar parpadeos visuales
    Future.delayed(const Duration(milliseconds: 500), () {
      _checkTimeInBackground();
    });
  }

  /// Verifica si el tiempo que estuvo minimizada excedió el límite
  Future<void> _checkTimeInBackground() async {
    // Doble validación de sesión
    bool isLoggedIn = await PrefUtils.getIsLoggedIn();
    if (!isLoggedIn) {
      if (mounted) setState(() => _isChecking = false);
      return;
    }

    if (_lastTimePaused != null) {
      final timeNow = DateTime.now();
      final difference = timeNow.difference(_lastTimePaused!);

      if (difference >= widget.duration) {
        // --- CASO: EXPIRADO EN SEGUNDO PLANO ---
        SessionTelemetry.sessionTimeoutLogout(
          enSegundoPlano: true,
          inactividad: difference,
        );
        await _performLogoutAndExit("Cerrando aplicación por seguridad...");
      } else {
        // --- CASO: NO EXPIRÓ ---
        _lastTimePaused = null;
        _startTimer();
        if (mounted) setState(() => _isChecking = false);
      }
    } else {
      // Reinicio rápido
      _startTimer();
      if (mounted) setState(() => _isChecking = false);
    }
  }

  // ------------------------------------------------------------------------
  // TIMER DE PANTALLA (FOREGROUND)
  // ------------------------------------------------------------------------
  void _startTimer() async {
    _timer?.cancel();

    // Si no hay sesión, no iniciamos nada.
    if (!await PrefUtils.getIsLoggedIn()) return;

    // Calculamos y mostramos cuándo expirará la sesión si no hay más actividad

    _timer = Timer(widget.duration, () async {
      // Al terminar el tiempo, validamos de nuevo por seguridad
      if (!await PrefUtils.getIsLoggedIn()) return;

      // --- CASO: EXPIRADO EN PANTALLA ---
      SessionTelemetry.sessionTimeoutLogout(
        enSegundoPlano: false,
        inactividad: widget.duration,
      );
      await _performLogoutAndExit("Cerrando aplicación por inactividad...");
    });
  }

  void _resetTimer() {
    if (!_isChecking) {
      _checkLoginAndSave(); // Guarda la hora para casos de muerte súbita
      _startTimer();
    }
  }

  /// Guarda la hora actual en disco solo si hay sesión
  Future<void> _checkLoginAndSave() async {
    if (await PrefUtils.getIsLoggedIn()) {
      PrefUtils.saveLastActiveTime();
    }
  }

  // ------------------------------------------------------------------------
  // LÓGICA DE CIERRE Y LIMPIEZA
  // ------------------------------------------------------------------------

  /// Ejecuta el proceso de cierre visual y lógico
  Future<void> _performLogoutAndExit(String message) async {
    if (mounted) {
      setState(() {
        _loadingMessage = message;
        _isChecking = true; // Asegura que el diálogo se muestre
      });
    }

    // 1. 🔌 CERRAR WEBSOCKET
    // Usamos la instancia singleton del servicio a través de DI
    try {
      getIt<IWebSocketService>().disconnect();
      debugPrint("🔌 WebSocket cerrado por inactividad.");
    } catch (e) {
      debugPrint("⚠️ Error al cerrar socket: $e");
    }

    // Ejecutamos tareas en paralelo para optimizar tiempo
    await Future.wait([
      // PrefUtils.clearSession() se llamará en onSessionExpired (main.dart)
      _clearMemoryCache(), // Borra imágenes de RAM
      Future.delayed(const Duration(seconds: 2)), // Tiempo de lectura UX
    ]);

    _lastTimePaused = null;

    // Procedemos a usar el callback para navegar al login
    widget.onSessionExpired();

    // Ocultar loading si seguimos montados (aunque probablemente navegamos)
    if (mounted) {
      setState(() {
        _isChecking = false;
      });
    }
  }

  /// 🧹 Limpieza profunda de recursos visuales
  Future<void> _clearMemoryCache() async {
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (e) {
      debugPrint("Error limpiando memoria: $e");
    }
  }

  // ------------------------------------------------------------------------
  // UI BUILD
  // ------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 1. DETECTOR DE TOQUES
        Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _resetTimer(),
          onPointerMove: (_) => _resetTimer(),
          onPointerUp: (_) => _resetTimer(),
          child: widget.child,
        ),

        // 2. OVERLAY DE CARGA / CIERRE
        if (_isChecking)
          Positioned.fill(
            child: DialogLoading(
              message: _loadingMessage,
            ),
          ),
      ],
    );
  }
}
