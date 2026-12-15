import 'package:flutter/material.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/permisos_usuario.dart';
import 'package:wms_app/features/user/presentation/models/permission_section.dart';
import 'package:wms_app/features/user/presentation/widgets/permission_section_card.dart';

/// Permisos del usuario en el chat: las mismas tarjetas de la pantalla de
/// permisos, solo las secciones que pidió el agente.
class PermisosUsuarioCard extends StatelessWidget {
  final PermisosUsuario permisos;
  const PermisosUsuarioCard({super.key, required this.permisos});

  @override
  Widget build(BuildContext context) {
    final secciones = PermissionSection.fromProfile(permisos.perfil)
        .where((s) => permisos.secciones.contains(s.title))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in secciones)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PermissionSectionCard(section: s),
          ),
      ],
    );
  }
}
