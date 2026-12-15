import 'package:flutter/material.dart';

/// Muestra una captura de pantalla a pantalla completa, con zoom.
/// [imagen] es el widget de la imagen (Image.memory o RawImage).
Future<void> mostrarVisorCaptura(BuildContext context, Widget imagen, {String titulo = 'Captura de pantalla'}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    useSafeArea: false,
    routeSettings: const RouteSettings(name: 'asistente_visor_captura'),
    builder: (ctx) => VisorCaptura(imagen: imagen, titulo: titulo),
  );
}

class VisorCaptura extends StatelessWidget {
  final Widget imagen;
  final String titulo;
  const VisorCaptura({super.key, required this.imagen, required this.titulo});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                const SizedBox(width: 16),
                Expanded(
                  child: Text(titulo, style: const TextStyle(color: Colors.white, fontSize: 15)),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
            Expanded(
              child: InteractiveViewer(
                maxScale: 4,
                child: Center(child: imagen),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Pellizca para hacer zoom',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
