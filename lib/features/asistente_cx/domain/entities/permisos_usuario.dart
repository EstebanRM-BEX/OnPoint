import 'package:equatable/equatable.dart';
import 'package:wms_app/features/user/domain/entities/user_configuration.dart';

/// Permisos del usuario para mostrarlos en el chat con las mismas tarjetas
/// de la pantalla de permisos. [secciones] son los títulos a mostrar.
class PermisosUsuario extends Equatable {
  final UserProfile perfil;
  final List<String> secciones;
  const PermisosUsuario({required this.perfil, required this.secciones});

  @override
  List<Object?> get props => [perfil, secciones];
}
