import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/utils/registro_errores_app.dart';
import 'package:wms_app/features/asistente_cx/presentation/utils/asistente_accesos.dart';
import 'package:wms_app/main.dart'; // Acceso al navigatorKey global

/// Muestra un diálogo de error con contenido scrolleable.
///
/// Usa el `navigatorKey` global (igual que HttpResponseHandler), por lo que
/// puede llamarse desde cualquier parte sin necesidad de un BuildContext.
///
/// Si ya hay un diálogo abierto con el MISMO mensaje no abre otro: varias
/// operaciones que fallan por la misma causa en ráfaga (p. ej. todas las
/// consultas a una base local que no abre) apilaban N diálogos idénticos y el
/// operario tenía que cerrarlos uno a uno con la flecha de atrás.
///
/// El mensaje queda en [RegistroErroresApp] (contexto para el asistente) y,
/// si el asistente está activo, el diálogo ofrece "Preguntar al asistente".
Future<void> showScrollableErrorDialog(String errorMessage) async {
  final context = navigatorKey.currentContext;
  if (context == null) return;
  RegistroErroresApp.registrar(errorMessage);
  if (!_mensajesAbiertos.add(errorMessage)) return;
  final conAsistente = AsistenteAccesos.instance.puedePreguntar;

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      title: const Text(
        '360 Software Informa',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.red, fontSize: 18),
      ),
      content: Container(
        constraints: const BoxConstraints(
          maxHeight: 300.0,
          minHeight: 50,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10), // Padding interno

        child: Scrollbar(
          thumbVisibility: true,
          child: SingleChildScrollView(
            child: Text(
              errorMessage, // Usamos el mensaje dinámico
              style: const TextStyle(color: Colors.black, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actionsOverflowAlignment: OverflowBarAlignment.center,
      actions: [
        if (conAsistente)
          TextButton.icon(
            onPressed: () => AsistenteAccesos.instance.preguntarPorError(
              errorMessage,
              () {
                if (Navigator.of(dialogContext).canPop()) Navigator.of(dialogContext).pop();
              },
            ),
            icon: Icon(Icons.support_agent_rounded, color: primaryColorApp, size: 20),
            label: Text('Preguntar al asistente', style: TextStyle(color: primaryColorApp)),
          ),
        ElevatedButton(
          onPressed: () {
            Navigator.of(dialogContext).pop(); // Cierra el diálogo
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColorApp,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text(
            'Aceptar',
            style: TextStyle(color: white),
          ),
        ),
      ],
    ),
  ).whenComplete(() => _mensajesAbiertos.remove(errorMessage));
}

/// Mensajes con un diálogo de error abierto ahora mismo.
final Set<String> _mensajesAbiertos = {};
