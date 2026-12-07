import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/utils/diagnostics/session_telemetry.dart';
import 'package:wms_app/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:wms_app/features/user/presentation/bloc/user_bloc.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/src/presentation/widgets/dialog_error_widget.dart';

/// Página de verificación de autenticación
///
/// Esta página valida la sesión del usuario al iniciar la aplicación
/// y redirige a la pantalla correspondiente según el estado de la sesión.
class CheckAuthPage extends StatefulWidget {
  const CheckAuthPage({super.key});

  @override
  State<CheckAuthPage> createState() => _CheckAuthPageState();
}

class _CheckAuthPageState extends State<CheckAuthPage> {
  /// El gate solo debe navegar una vez. `UserBloc` es global y otras pantallas
  /// (p.ej. Expedición) re-disparan `LoadUserInfoEvent`, emitiendo `UserLoaded`
  /// de nuevo; sin esta bandera, este listener robaba la navegación y rebotaba
  /// al usuario a /home. Con ella, solo reacciona al primer `UserLoaded` (el
  /// del arranque) e ignora los posteriores.
  bool _yaNavego = false;

  /// Sale del gate hacia 'enterprice' quitando todo el stack.
  ///
  /// Antes se hacía `showScrollableErrorDialog` + `pushReplacementNamed`: el
  /// replace sustituía al DIÁLOGO (la ruta de arriba), no a esta página, así
  /// que `CheckAuthPage` quedaba viva debajo con sus listeners, y el diálogo
  /// se cruzaba con la transición de la página (parpadeo blanco ↔ diálogo).
  /// Ahora se navega primero y el error se muestra ya sobre 'enterprice'.
  void _irAEnterprise(String motivo, String? error, {bool reportar = true}) {
    if (_yaNavego) return;
    _yaNavego = true;
    _retryTimer?.cancel();
    if (reportar) {
      SessionTelemetry.forcedEnterpriseRedirect(motivo: motivo, mensaje: error);
    }
    Navigator.pushNamedAndRemoveUntil(context, 'enterprice', (_) => false);
    if (error != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => showScrollableErrorDialog(error),
      );
    }
  }

  /// Reintentos automáticos de `LoadUserInfoEvent` ante fallos de red al
  /// arrancar. Antes un corte de red de un segundo al relanzar la app (tras un
  /// OOM o un kill) mandaba al operario a 'enterprice' como si la sesión
  /// hubiera caído.
  static const _maxReintentos = 3;
  int _reintentos = 0;
  Timer? _retryTimer;

  /// Mensaje del último fallo de red cuando se agotaron los reintentos: el
  /// gate muestra "Reintentar" en vez del spinner.
  String? _errorRed;

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  void _onErrorTransitorio(BuildContext context, String mensaje) {
    if (_reintentos >= _maxReintentos) {
      setState(() => _errorRed = mensaje);
      return;
    }
    _reintentos++;
    final userBloc = context.read<UserBloc>();
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: 2 * _reintentos), () {
      if (!mounted || _yaNavego) return;
      userBloc.add(LoadUserInfoEvent());
    });
  }

  void _reintentarManual(BuildContext context) {
    setState(() {
      _errorRed = null;
      _reintentos = 0;
    });
    context.read<UserBloc>().add(LoadUserInfoEvent());
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<AuthBloc>()..add(ValidateSessionEvent()),
      child: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthValid) {
            // Sesión válida - registrar dispositivo para verificar autorización
            context.read<UserBloc>().add(RegisterDeviceEvent());
          } else if (state is AuthNotLoggedIn) {
            // Sin sesión guardada: flujo normal, no se reporta.
            if (_yaNavego) return;
            _yaNavego = true;
            Navigator.pushNamedAndRemoveUntil(
                context, 'enterprice', (_) => false);
          } else if (state is AuthExpired) {
            // Expiración legítima de 12 h: no es una salida forzada.
            SessionTelemetry.sessionExpiredOnStart();
            _irAEnterprise('AuthExpired', null, reportar: false);
          } else if (state is AuthError) {
            _irAEnterprise('AuthError', null);
          }
        },
        child: BlocListener<UserBloc, UserState>(
          listener: (context, state) {
            if (_yaNavego) return;
            // El registro no respondió (red lenta, timeout, servidor caído):
            // la sesión guardada sigue siendo válida. Antes esto mandaba a
            // 'enterprice' y, tras un cierre de la app, el operario "perdía la
            // sesión" solo porque Odoo tardó en contestar al relanzar.
            if (state is DeviceRegistrationFailure && state.isTransient) {
              context.read<UserBloc>().add(LoadUserInfoEvent());
              return;
            }
            if (state is UserError && state.isTransient) {
              _onErrorTransitorio(context, state.message);
              return;
            }
            if (state is UserError) {
              _irAEnterprise('UserError', state.message);
              return;
            }
            if (state is DeviceRegistrationFailure) {
              _irAEnterprise('DeviceRegistrationFailure', state.message);
              return;
            }
            if (state is UserLoaded) {
              _yaNavego = true;
              // Remove-all, no replace: si hay un diálogo arriba, el replace
              // lo sustituye a él y este gate queda vivo debajo de Home.
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/home',
                (_) => false,
              );
            }
          },
          child: Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: _errorRed == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.wifi_off,
                              size: 48, color: primaryColorApp),
                          const SizedBox(height: 12),
                          const Text(
                            'No se pudo conectar con el servidor',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Tu sesión sigue activa. Revisa la conexión e intenta de nuevo.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: grey),
                          ),
                          const SizedBox(height: 16),
                          Builder(
                            builder: (ctx) => ElevatedButton.icon(
                              onPressed: () => _reintentarManual(ctx),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColorApp,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Reintentar'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Sin red ni config guardada el operario quedaba
                          // atrapado aquí: permite ir a cambiar de servidor.
                          TextButton(
                            onPressed: () => _irAEnterprise(
                              'CambiarServidorManual',
                              null,
                              reportar: false,
                            ),
                            child: const Text(
                              'Cambiar servidor',
                              style: TextStyle(color: primaryColorApp),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
