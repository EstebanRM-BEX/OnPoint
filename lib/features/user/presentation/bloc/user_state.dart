import 'package:equatable/equatable.dart';
import '../../domain/entities/device_info.dart';
import '../../domain/entities/user_configuration.dart';
import '../../domain/entities/user_location.dart';
import '../../domain/entities/user_novelty.dart';

abstract class UserState extends Equatable {
  const UserState();

  @override
  List<Object?> get props => [];
}

class UserInitial extends UserState {}

class UserLoading extends UserState {}

/// Aviso liviano: no hay conexión real a internet, se están mostrando los
/// permisos/datos guardados localmente en vez de los más recientes del
/// servidor. No bloquea la carga (que sigue con la config en caché).
class UserOfflineWarning extends UserState {}

class UserLoaded extends UserState {
  final UserConfiguration configuration;
  final DeviceInfo deviceInfo;
  final List<UserLocation> locations;
  final List<Novedad> novelties;

  const UserLoaded({
    required this.configuration,
    required this.deviceInfo,
    this.locations = const [],
    this.novelties = const [],
  });

  UserLoaded copyWith({
    UserConfiguration? configuration,
    DeviceInfo? deviceInfo,
    List<UserLocation>? locations,
    List<Novedad>? novelties,
  }) {
    return UserLoaded(
      configuration: configuration ?? this.configuration,
      deviceInfo: deviceInfo ?? this.deviceInfo,
      locations: locations ?? this.locations,
      novelties: novelties ?? this.novelties,
    );
  }

  @override
  List<Object?> get props => [configuration, deviceInfo, locations, novelties];
}

class UserError extends UserState {
  final String message;

  /// true cuando el fallo fue de red (sin conexión, timeout, sin caché por
  /// estar offline): el servidor nunca rechazó la sesión, así que el arranque
  /// no debe mandar al operario a 'enterprice'.
  final bool isTransient;

  const UserError(this.message, {this.isTransient = false});

  @override
  List<Object?> get props => [message, isTransient];
}

class DeviceRegistrationSuccess extends UserState {}

class DeviceRegistrationFailure extends UserState {
  final String message;

  /// true cuando la petición de registro no llegó a responder (red, timeout,
  /// error del servidor). No significa que el dispositivo no esté autorizado:
  /// el servidor nunca dijo que no.
  final bool isTransient;

  const DeviceRegistrationFailure(this.message, {this.isTransient = false});
}

class DeviceRegistrationLoading extends UserState {}

class UserLocationsLoaded extends UserState {
  /// Ubicaciones guardadas en SQLite tras la sincronización.
  final int total;

  const UserLocationsLoaded({required this.total});

  @override
  List<Object?> get props => [total];
}

class UserLocationsLoading extends UserState {}

class UserLocationsError extends UserState {
  final String message;

  const UserLocationsError(this.message);

  @override
  List<Object?> get props => [message];
}

class UserNoveltiesLoaded extends UserState {
  final List<Novedad> novelties;

  const UserNoveltiesLoaded({required this.novelties});

  @override
  List<Object?> get props => [novelties];
}

class UserNoveltiesLoading extends UserState {}

class UserNoveltiesError extends UserState {
  final String message;
  const UserNoveltiesError(this.message);
}

class DeviceInfoLoaded extends UserState {
  final DeviceInfo deviceInfo;

  const DeviceInfoLoaded({required this.deviceInfo});

  @override
  List<Object?> get props => [deviceInfo];
}

class DeviceInfoLoading extends UserState {}

class DeviceInfoError extends UserState {
  final String message;

  const DeviceInfoError(this.message);

  @override
  List<Object?> get props => [message];
}

class LoadLocationsCountSuccess extends UserState {
  final int count;
  const LoadLocationsCountSuccess(this.count);

  @override
  List<Object?> get props => [count];
}

class LoadNoveltiesCountSuccess extends UserState {
  final int count;
  const LoadNoveltiesCountSuccess(this.count);

  @override
  List<Object?> get props => [count];
}

class LoadWarehousesCountSuccess extends UserState {
  final int count;
  const LoadWarehousesCountSuccess(this.count);

  @override
  List<Object?> get props => [count];
}

/// Descargas bajo demanda (ubicaciones / novedades). El `message` permite
/// reusar los mismos estados para ambos botones con su texto propio.
class DownloadUserDataLoading extends UserState {
  final String message;
  const DownloadUserDataLoading(this.message);

  @override
  List<Object?> get props => [message];
}

class DownloadUserDataSuccess extends UserState {
  final String message;
  const DownloadUserDataSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

class DownloadUserDataError extends UserState {
  final String message;
  const DownloadUserDataError(this.message);

  @override
  List<Object?> get props => [message];
}
