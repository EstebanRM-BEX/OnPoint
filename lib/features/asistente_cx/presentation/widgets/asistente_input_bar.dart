import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/voz_asistente.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/boton_microfono.dart';

/// Barra de entrada del chat, lista para el escáner de la PDA (keyboard
/// wedge): el campo conserva el foco con el teclado oculto, el Enter físico
/// envía y lo escaneado mientras el agente responde se envía al terminar.
/// Con [voz], el campo vacío muestra un micrófono para dictar.

class AsistenteInputBar extends StatefulWidget {
  final bool enabled;
  final ValueChanged<String> onEnviar;
  final VozAsistente? voz;

  /// Botón a la izquierda del campo (por ejemplo, adjuntar la pantalla).
  final Widget? accion;

  /// Contenido sobre el campo (por ejemplo, la miniatura de lo adjunto).
  final Widget? adjunto;
  const AsistenteInputBar({
    super.key,
    required this.enabled,
    required this.onEnviar,
    this.voz,
    this.accion,
    this.adjunto,
  });

  @override
  State<AsistenteInputBar> createState() => _AsistenteInputBarState();
}

class _AsistenteInputBarState extends State<AsistenteInputBar> {
  final _controller = TextEditingController();
  late final FocusNode _focus = FocusNode(onKeyEvent: _onKey);

  /// Llegó un Enter mientras el agente respondía: se envía al terminar.
  bool _pendiente = false;

  @override
  void initState() {
    super.initState();
    // Al abrir el chat ya se puede escanear, sin mostrar el teclado.
    WidgetsBinding.instance.addPostFrameCallback((_) => _enfocarSinTeclado());
  }

  @override
  void didUpdateWidget(AsistenteInputBar old) {
    super.didUpdateWidget(old);
    if (!old.enabled && widget.enabled) {
      if (_pendiente) {
        _pendiente = false;
        _enviar();
      }
      _enfocarSinTeclado();
    }
  }

  /// Deja el foco en el campo (para el escáner) y oculta el teclado en
  /// pantalla. Si el usuario toca el campo, el teclado vuelve a salir.
  void _enfocarSinTeclado() {
    if (!mounted) return;
    _focus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    });
  }

  /// Enter físico (escáner o teclado) envía en vez de saltar de línea.
  /// Shift+Enter sigue haciendo salto de línea.
  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    final esEnter =
        e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!esEnter || HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    if (e is KeyDownEvent) {
      if (widget.enabled) {
        _enviar();
      } else if (_controller.text.trim().isNotEmpty) {
        _pendiente = true;
      }
    }
    return KeyEventResult.handled;
  }

  void _enviar() {
    final t = _controller.text.trim();
    if (t.isEmpty || !widget.enabled) return;
    widget.onEnviar(t);
    _controller.clear();
  }

  /// Toca el micrófono: empieza a dictar o, si ya escucha, termina y envía.
  Future<void> _dictar() async {
    final voz = widget.voz;
    if (voz == null) return;
    if (voz.escuchando) {
      await voz.detener();
      return;
    }
    await voz.escuchar(
      onParcial: _ponerTexto,
      onFinal: (t) {
        if (!mounted) return;
        _ponerTexto(t);
        if (widget.enabled) {
          _enviar();
        } else {
          _pendiente = true;
        }
      },
    );
  }

  void _ponerTexto(String t) {
    if (!mounted) return;
    _controller.value = TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }

  @override
  void dispose() {
    widget.voz?.cancelar();
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: white,
        boxShadow: [BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.voz != null) _AvisoVoz(voz: widget.voz!),
            if (widget.adjunto != null) widget.adjunto!,
            Padding(
              padding: EdgeInsets.fromLTRB(widget.accion == null ? 12 : 0, 8, 8, 8),
              child: Row(
                children: [
                  if (widget.accion != null) widget.accion!,
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _enviar(),
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Pregúntale al asistente…',
                        hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        filled: true,
                        fillColor: const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ListenableBuilder(
                    listenable: Listenable.merge([_controller, widget.voz]),
                    builder: (_, __) {
                      final voz = widget.voz;
                      if (voz != null && (voz.escuchando || _controller.text.trim().isEmpty)) {
                        return BotonMicrofono(
                          escuchando: voz.escuchando,
                          enabled: widget.enabled,
                          onTap: _dictar,
                        );
                      }
                      final activo = widget.enabled && _controller.text.trim().isNotEmpty;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: activo ? primaryColorApp : const Color(0xFFCBD5E1),
                        ),
                        child: IconButton(
                          onPressed: activo ? _enviar : null,
                          icon: const Icon(Icons.send_rounded, color: white, size: 20),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Línea sobre la barra: "Escuchando…" o el error del dictado.
class _AvisoVoz extends StatelessWidget {
  final VozAsistente voz;
  const _AvisoVoz({required this.voz});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: voz,
      builder: (_, __) {
        final error = voz.error;
        if (!voz.escuchando && error == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(
            children: [
              Icon(
                error != null ? Icons.mic_off_rounded : Icons.graphic_eq_rounded,
                size: 16,
                color: error != null ? const Color(0xFFEF4444) : primaryColorApp,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  error ?? 'Escuchando… toca ■ cuando termines',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
              ),
              if (error != null)
                InkWell(
                  onTap: voz.limpiarError,
                  child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF94A3B8)),
                ),
            ],
          ),
        );
      },
    );
  }
}
