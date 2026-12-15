import 'package:flutter/material.dart';
import 'package:wms_app/features/info_rapida/domain/entities/config_info_rapida_usuario.dart';
import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';
import 'package:wms_app/features/info_rapida/domain/usecases/get_configuracion_usuario_usecase.dart';
import 'package:wms_app/features/info_rapida/presentation/navigation/info_rapida_navigator.dart';
import 'package:wms_app/injection_container.dart';

/// Abre el resultado en la pantalla real de Información Rápida, con los
/// permisos del usuario (editar, transferir).
Future<void> abrirEnInfoRapida(BuildContext context, InfoRapida info) async {
  final result = await getIt<GetConfiguracionUsuarioUseCase>()(
    const GetConfiguracionUsuarioParams(),
  );
  final config = result.match((_) => const ConfigInfoRapidaUsuario(), (c) => c);
  if (!context.mounted) return;
  await InfoRapidaNavigator.abrirResultado(context, info, config: config);
}

/// Botón "Abrir en Información Rápida" que va al pie de cada resultado.
class AbrirInfoRapidaButton extends StatelessWidget {
  final InfoRapida info;
  final String texto;
  const AbrirInfoRapidaButton({super.key, required this.info, required this.texto});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => abrirEnInfoRapida(context, info),
        icon: const Icon(Icons.open_in_new, size: 16),
        label: Text(texto, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
