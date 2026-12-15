import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/mensaje_asistente.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/visor_captura.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/agente_avatar.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/ficha_resumen_card.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/opciones_elegibles_card.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/informe_operacion_card.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/permisos_usuario_card.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/productos_encontrados_card.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/resultado_info_rapida.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/texto_formateado_agente.dart';
import 'package:wms_app/features/asistente_cx/presentation/widgets/votos_respuesta.dart';

class MensajeAsistenteBubble extends StatelessWidget {
  final MensajeAsistente mensaje;

  /// Si se da, la respuesta muestra 👍 / 👎 (solo respuestas con turno).
  final OnVotar? onVotar;
  const MensajeAsistenteBubble({super.key, required this.mensaje, this.onVotar});

  static const _etiquetas = {
    'consultar_por_codigo_barras': 'Código de barras',
    'consultar_por_id': 'Consulta por ID',
    'stock_de_producto': 'Existencias',
    'listar_ubicaciones': 'Ubicaciones',
    'listar_novedades': 'Novedades',
    'mis_bodegas': 'Bodegas',
    'mis_permisos': 'Permisos',
    'ubicacion_mas_cercana': 'Más cercana',
    'listar_tipos_empaque': 'Empaques',
    'buscar_producto': 'Búsqueda',
    'actualizar_producto': 'Edición',
    'actualizar_ubicacion': 'Edición',
    'info_dispositivo': 'Equipo',
    'consultar_documento': 'Documento',
    'informe_documentos': 'Informe',
    'lotes_de_producto': 'Lotes',
    'registrar_conteo': 'Conteo',
    'codigo_conteo': 'Código',
  };

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width * 0.78;
    return switch (mensaje.autor) {
      AutorMensaje.usuario => _usuario(ancho),
      AutorMensaje.agente => _agente(ancho),
      AutorMensaje.sistema => _error(),
    };
  }

  Widget _usuario(double ancho) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: ancho),
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [primaryColorApp, Color(0xFF0B7FC4)]),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mensaje.captura case final c?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Builder(
                    builder: (context) => GestureDetector(
                      onTap: () => mostrarVisorCaptura(
                        context,
                        Image.memory(c, fit: BoxFit.contain, gaplessPlayback: true),
                        titulo: 'Pantalla enviada',
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(c, height: 140, fit: BoxFit.contain, gaplessPlayback: true),
                      ),
                    ),
                  ),
                ),
              Text(mensaje.texto, style: const TextStyle(color: white, fontSize: 14, height: 1.35)),
            ],
          ),
        ),
      );

  Widget _agente(double ancho) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _burbujaAgente(ancho),
          if (mensaje.encontrados.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 38, top: 4, bottom: 8),
              child: ProductosEncontradosCard(productos: mensaje.encontrados),
            ),
          for (final f in mensaje.fichas)
            Padding(
              padding: const EdgeInsets.only(left: 38, top: 4, bottom: 4),
              child: FichaResumenCard(ficha: f),
            ),
          for (final i in mensaje.informes)
            Padding(
              padding: const EdgeInsets.only(left: 38, top: 4, bottom: 4),
              child: InformeOperacionCard(informe: i),
            ),
          for (final p in mensaje.permisos)
            Padding(
              padding: const EdgeInsets.only(left: 38, top: 4, bottom: 4),
              child: PermisosUsuarioCard(permisos: p),
            ),
          if (mensaje.opciones.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 38, top: 4, bottom: 8),
              child: OpcionesElegiblesCard(opciones: mensaje.opciones),
            ),
          // Producto o ubicación consultados, como en Información Rápida.
          for (final info in mensaje.resultados)
            Padding(
              padding: const EdgeInsets.only(left: 38, top: 4, bottom: 8),
              child: ResultadoInfoRapida(info: info),
            ),
          if (onVotar != null && mensaje.turnoId != null)
            Padding(
              padding: const EdgeInsets.only(left: 32),
              child: VotosRespuesta(voto: mensaje.voto, onVotar: onVotar!),
            ),
        ],
      );

  Widget _burbujaAgente(double ancho) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const AgenteAvatar(),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                constraints: BoxConstraints(maxWidth: ancho),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: const BoxDecoration(
                  color: white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                    bottomLeft: Radius.circular(4),
                  ),
                  boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextoFormateadoAgente(texto: mensaje.texto, color: const Color(0xFF1E293B)),
                    if (mensaje.herramientas.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: mensaje.herramientas.toSet().map(_chip).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _chip(String herramienta) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: primaryColorApp.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_done_outlined, size: 12, color: primaryColorApp),
            const SizedBox(width: 4),
            Text(
              _etiquetas[herramienta] ?? herramienta,
              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: primaryColorApp),
            ),
          ],
        ),
      );

  Widget _error() => mensaje.limite ? _limite() : Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                mensaje.texto,
                style: const TextStyle(color: Color(0xFF991B1B), fontSize: 13, height: 1.35),
              ),
            ),
          ],
        ),
      );

  /// Aviso de tope de uso: ámbar, con título, para que no parezca una falla.
  Widget _limite() => Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.hourglass_bottom_rounded, color: Color(0xFFB45309), size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Límite de uso',
                    style: TextStyle(color: Color(0xFF92400E), fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mensaje.texto,
                    style: const TextStyle(color: Color(0xFF78350F), fontSize: 13, height: 1.35),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
