import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/asistente_remote_data_source.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/voz_asistente.dart';
import 'package:wms_app/features/asistente_cx/data/repositories/asistente_cx_repository_impl.dart';
import 'package:wms_app/features/asistente_cx/presentation/asistente_cx_controller.dart';
import 'package:wms_app/features/asistente_cx/presentation/bloc/asistente_cx_bloc.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/abrir_modulo.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/asistente_accesos.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/captura_pantalla.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/asistente_burbuja.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/asistente_chat_panel.dart';
import 'package:wms_app/features/printing/presentation/widgets/modal_printers_list.dart';
import 'package:wms_app/src/api/api_request_service.dart';

/// Burbuja flotante y arrastrable del asistente, por encima de toda la app.
/// Va en `MaterialApp.builder`. Se oculta desde Perfil.
class AsistenteCxOverlay extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  const AsistenteCxOverlay({super.key, required this.child, required this.navigatorKey});

  @override
  State<AsistenteCxOverlay> createState() => _AsistenteCxOverlayState();
}

class _AsistenteCxOverlayState extends State<AsistenteCxOverlay> {
  static const _size = 54.0;
  static const _margin = 8.0;

  /// Un solo bloc para toda la app: la conversación sigue al minimizar.
  late final AsistenteCxBloc _bloc = AsistenteCxBloc(
    AsistenteCxRepositoryImpl(AsistenteRemoteDataSource(), AgenteToolsExecutor(ApiRequestService())),
  );

  /// Dictado y lectura en voz alta; vive con el bloc para conservar el ajuste.
  final _voz = VozAsistente();

  Offset? _position;
  bool _abierto = false;

  /// Pantalla que quedó detrás del chat la última vez que se abrió.
  PantallaTomada? _pantalla;
  final _adjuntarPantalla = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    AsistenteCxController.instance.load();
    AsistenteCxController.instance.addListener(_actualizarDisponible);
    AsistenteAccesos.instance.registrar(_preguntarPorError);
    AgenteToolsExecutor.imprimirDocumento = _imprimir;
    AgenteToolsExecutor.abrirEnPantalla = _abrirEnPantalla;
    _actualizarDisponible();
  }

  /// "Imprimir" desde una tarjeta del chat (por ejemplo, terminar recepción).
  Future<void> _imprimir(int id, int bodegaId) async {
    final ctx = widget.navigatorKey.currentContext;
    if (ctx == null) return;
    await ModalPrintersList.show(ctx, resIds: [id], modulo: 'stock.picking', companyId: bodegaId);
  }

  /// "Abrir en …" desde el chat: va a la lista del módulo (cierra el chat) y
  /// la lista abre el documento con su propio flujo.
  void _abrirEnPantalla(String tipo, String documento) {
    final ctx = widget.navigatorKey.currentContext;
    if (ctx == null) return;
    AbrirModulo.abrir(ctx, tipo, documento);
  }

  void _actualizarDisponible() =>
      AsistenteAccesos.instance.disponible = AsistenteCxController.instance.visible;

  @override
  void dispose() {
    AsistenteCxController.instance.removeListener(_actualizarDisponible);
    AsistenteAccesos.instance.quitar();
    if (AgenteToolsExecutor.imprimirDocumento == _imprimir) AgenteToolsExecutor.imprimirDocumento = null;
    if (AgenteToolsExecutor.abrirEnPantalla == _abrirEnPantalla) AgenteToolsExecutor.abrirEnPantalla = null;
    _bloc.close();
    _voz.dispose();
    _pantalla?.liberar();
    _adjuntarPantalla.dispose();
    super.dispose();
  }

  /// Toma la pantalla actual (antes de que el chat la tape).
  Future<void> _tomarPantalla() async {
    final nueva = await CapturaPantalla.tomar();
    _pantalla?.liberar();
    _pantalla = nueva;
    _adjuntarPantalla.value = false;
  }

  /// Botón "Preguntar al asistente" de un diálogo de error: captura con el
  /// diálogo visible, lo cierra, abre el chat y pregunta.
  Future<void> _preguntarPorError(String mensaje, VoidCallback cerrarDialogo) async {
    if (_abierto) return cerrarDialogo();
    await _tomarPantalla();
    cerrarDialogo();
    final p = _pantalla;
    final captura = p == null ? null : await CapturaPantalla.adjuntar(p);
    _bloc.add(EnviarMensajeEvent(
      'Me salió este error en la app: "$mensaje". ¿Qué significa y qué debo hacer?',
      captura: captura,
    ));
    await _abrir(tomarPantalla: false);
  }

  Future<void> _abrir({bool tomarPantalla = true}) async {
    if (_abierto || widget.navigatorKey.currentContext == null) return;
    if (tomarPantalla) await _tomarPantalla();
    final ctx = widget.navigatorKey.currentContext;
    if (!mounted || ctx == null || !ctx.mounted || _abierto) return;
    setState(() => _abierto = true);
    await showModalBottomSheet<void>(
      context: ctx,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      routeSettings: const RouteSettings(name: 'asistente_cx_panel'),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetCtx).height * 0.88,
          child: BlocProvider.value(
            value: _bloc,
            child: AsistenteChatPanel(
              voz: _voz,
              pantalla: _pantalla,
              adjuntarPantalla: _adjuntarPantalla,
              onCerrar: () => Navigator.of(sheetCtx).pop(),
            ),
          ),
        ),
      ),
    );
    _voz.callar();
    if (mounted) setState(() => _abierto = false);
  }

  Offset _clamp(Offset d, Size screen) {
    final pad = MediaQuery.paddingOf(context);
    return Offset(
      d.dx.clamp(_margin, math.max(_margin, screen.width - _size - _margin)),
      d.dy.clamp(
        pad.top + _margin,
        math.max(pad.top + _margin, screen.height - _size - pad.bottom - _margin),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Stack(
      children: [
        // Lo que se captura para el asistente: la app, sin la burbuja.
        RepaintBoundary(key: CapturaPantalla.clave, child: widget.child),
        ListenableBuilder(
          listenable: AsistenteCxController.instance,
          builder: (context, _) {
            if (!AsistenteCxController.instance.visible || _abierto) {
              return const SizedBox.shrink();
            }
            final pos = _clamp(
              _position ?? Offset(screen.width - _size - 12, screen.height * 0.72),
              screen,
            );
            return Positioned(
              left: pos.dx,
              top: pos.dy,
              child: GestureDetector(
                onPanUpdate: (d) => setState(() => _position = _clamp(pos + d.delta, screen)),
                onTap: () => _abrir(),
                child: BlocBuilder<AsistenteCxBloc, AsistenteCxState>(
                  bloc: _bloc,
                  buildWhen: (a, b) => a.esperando != b.esperando,
                  builder: (_, state) => AsistenteBurbuja(size: _size, ocupado: state.esperando),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
