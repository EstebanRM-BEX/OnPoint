import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/asistente_cx/data/config/asistente_config.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/voto_respuesta.dart';

class AsistenteException implements Exception {
  final String mensaje;

  /// La conversación quedó en un estado que el servidor no acepta: hay que
  /// empezar una nueva.
  final bool reiniciar;

  /// Tope de uso al que se llegó (motivo del proxy): diario, usuario,
  /// dispositivo, frecuencia, capturas o conversacion. null = error común.
  final String? tope;
  const AsistenteException(this.mensaje, {this.reiniciar = false, this.tope});

  /// Aviso claro para cada tope; [respaldo] es el texto del servidor.
  static String textoTope(String motivo, String? respaldo) => switch (motivo) {
        'usuario' => 'Llegaste a tu límite de uso del asistente por hoy. Vuelve a intentarlo mañana o pide ayuda a tu supervisor.',
        'dispositivo' => 'Este equipo llegó a su límite de uso del asistente por hoy. Puedes usarlo desde otro equipo o mañana.',
        'diario' => 'El asistente llegó al límite de uso de hoy para toda la empresa. Vuelve a intentarlo mañana.',
        'frecuencia' => 'Estás enviando muchas preguntas seguidas. Espera un minuto y vuelve a intentarlo.',
        'capturas' => 'Ya enviaste el máximo de capturas en esta conversación. Puedes seguir preguntando sin imagen o empezar una conversación nueva.',
        'conversacion' => 'Esta conversación llegó a su largo máximo.',
        _ => respaldo ?? 'Llegaste a un límite de uso del asistente.',
      };
  @override
  String toString() => mensaje;
}

/// Servidor de Odoo y sesión de la app, con los que el proxy da el token.
class SesionOdooApp {
  final String cliente;
  final String sessionId;
  const SesionOdooApp({required this.cliente, required this.sessionId});
}

/// Llamada a una herramienta que el agente le pide a la app.
class LlamadaHerramienta {
  final String id;
  final String nombre;
  final Map<String, dynamic> args;

  const LlamadaHerramienta({required this.id, required this.nombre, required this.args});
}

/// Una respuesta de Claude. [contenido] son los bloques tal como llegaron
/// (incluido el thinking): se devuelven sin cambios en la siguiente vuelta.
class SalidaTurno {
  final List<Map<String, dynamic>> contenido;
  final String? stopReason;

  const SalidaTurno({required this.contenido, this.stopReason});

  List<String> get textos => [
        for (final b in contenido)
          if (b['type'] == 'text' && '${b['text'] ?? ''}'.trim().isNotEmpty) '${b['text']}'.trim(),
      ];

  List<LlamadaHerramienta> get llamadas => [
        for (final b in contenido)
          if (b['type'] == 'tool_use')
            LlamadaHerramienta(
              id: '${b['id']}',
              nombre: '${b['name']}',
              args: b['input'] is Map ? Map<String, dynamic>.from(b['input'] as Map) : const {},
            ),
      ];
}

/// Cliente del proxy del asistente (`POST /v1/chat`). El proxy agrega las
/// instrucciones y las herramientas y llama a Claude; la app solo manda el
/// historial de la conversación.
class AsistenteRemoteDataSource {
  final http.Client _client;
  final Future<String> Function() _deviceId;
  final Future<Map<String, String>> Function() _perfil;
  final Future<SesionOdooApp> Function() _sesionOdoo;
  final DateTime Function() _ahora;
  Map<String, String>? _perfilCache;

  /// Token corto que da el proxy a cambio de la sesión de Odoo (12 h).
  String? _token;
  DateTime? _expira;

  AsistenteRemoteDataSource({
    http.Client? client,
    Future<String> Function()? deviceId,
    Future<Map<String, String>> Function()? perfil,
    Future<SesionOdooApp> Function()? sesionOdoo,
    DateTime Function()? ahora,
  })  : _client = client ?? http.Client(),
        _deviceId = deviceId ?? PrefUtils.getDeviceIdPDA,
        _perfil = perfil ?? perfilActual,
        _sesionOdoo = sesionOdoo ?? sesionOdooActual,
        _ahora = ahora ?? DateTime.now;

  /// Datos de la PDA para el dashboard. Usuario y cliente los pone el proxy
  /// desde el token (validado con Odoo), no desde aquí.
  static Future<Map<String, String>> perfilActual() async {
    String version = '';
    try {
      final info = await PackageInfo.fromPlatform();
      version = '${info.version}+${info.buildNumber}';
    } catch (_) {}
    return {
      'modelo_pda': await PrefUtils.getModeloPDA(),
      'version_app': version,
    };
  }

  /// Servidor de Odoo y `session_id` de la sesión con la que trabaja la app.
  static Future<SesionOdooApp> sesionOdooActual() async {
    final cookie = await PrefUtils.getCookie();
    final m = RegExp(r'session_id=([^;,\s]+)').firstMatch(cookie);
    return SesionOdooApp(cliente: await PrefUtils.getEnterprise(), sessionId: m?.group(1) ?? '');
  }

  /// [conversacionId] y [turnoId] agrupan las llamadas en el dashboard:
  /// un turno es una pregunta del usuario con todas sus vueltas.
  /// [herramientasOcultas] no se le mandan a Claude (permisos del usuario).
  Future<SalidaTurno> chat(
    List<Map<String, dynamic>> messages, {
    String conversacionId = '',
    String turnoId = '',
    List<String> herramientasOcultas = const [],
  }) async {
    if (!AsistenteConfig.habilitado) {
      throw const AsistenteException(
        'Falta configurar el asistente. Compila con ASISTENTE_URL y ASISTENTE_APP_KEY.',
      );
    }
    final cuerpo = {
      'messages': messages,
      'contexto': {
        ...await _perfilSeguro(),
        'conversacion_id': conversacionId,
        'turno_id': turnoId,
      },
      // Herramientas que el usuario no puede usar por sus permisos.
      if (herramientasOcultas.isNotEmpty) 'herramientas_ocultas': herramientasOcultas,
    };
    var r = await _post('/v1/chat', cuerpo, token: await _asegurarToken());
    if (r.statusCode == 401 && _codigo(r) == 'token') {
      // El token venció o lo invalidaron: se pide otro una vez.
      _token = null;
      r = await _post('/v1/chat', cuerpo, token: await _asegurarToken());
    }
    return parsear(r.statusCode, utf8.decode(r.bodyBytes));
  }

  /// Guarda el like o dislike de un turno en el proxy (dashboard de revisión).
  Future<void> feedback(
    String turnoId,
    VotoRespuesta voto, {
    MotivoDislike? motivo,
    String? comentario,
  }) async {
    final c = comentario?.trim();
    final cuerpo = {
      'turno_id': turnoId,
      'voto': voto.api,
      if (voto == VotoRespuesta.dislike && motivo != null) 'motivo': motivo.api,
      if (voto == VotoRespuesta.dislike && c != null && c.isNotEmpty) 'comentario': c,
    };
    var r = await _post('/v1/feedback', cuerpo, token: await _asegurarToken());
    if (r.statusCode == 401 && _codigo(r) == 'token') {
      _token = null;
      r = await _post('/v1/feedback', cuerpo, token: await _asegurarToken());
    }
    if (r.statusCode != 200) {
      throw AsistenteException(
        r.statusCode == 404 ? 'Esa respuesta ya no se puede calificar.' : 'No se pudo guardar tu calificación.',
      );
    }
  }

  /// Devuelve un token vigente; si falta o vence en menos de 5 min, pide otro.
  Future<String> _asegurarToken() async {
    final t = _token;
    final exp = _expira;
    if (t != null && exp != null && exp.isAfter(_ahora().add(const Duration(minutes: 5)))) return t;

    final sesion = await _sesionOdoo();
    if (sesion.cliente.isEmpty || sesion.sessionId.isEmpty) {
      throw const AsistenteException('No hay sesión del WMS. Vuelve a iniciar sesión en la app.');
    }
    final r = await _post('/v1/sesion', {'cliente': sesion.cliente, 'session_id': sesion.sessionId});
    final body = utf8.decode(r.bodyBytes);
    Map<String, dynamic>? json;
    try {
      json = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {}
    if (r.statusCode != 200 || json?['token'] is! String) {
      final error = json?['error'] is String ? json!['error'] as String : null;
      if (_codigoDe(json) == 'sesion_odoo') {
        throw const AsistenteException('Tu sesión del WMS venció. Vuelve a iniciar sesión en la app.');
      }
      if (r.statusCode == 401) {
        throw const AsistenteException('La app no está autorizada para usar el asistente.');
      }
      throw AsistenteException(error ?? 'No se pudo abrir la sesión del asistente (${r.statusCode}).');
    }
    _token = json!['token'] as String;
    _expira = DateTime.tryParse('${json['expira']}') ?? _ahora().add(const Duration(hours: 1));
    return _token!;
  }

  Future<http.Response> _post(String ruta, Map<String, dynamic> cuerpo, {String? token}) async {
    try {
      return await _client
          .post(
            Uri.parse('${AsistenteConfig.url}$ruta'),
            headers: {
              'X-App-Key': AsistenteConfig.appKey,
              'X-Device-Id': idSeguro(await _deviceId()),
              if (token != null) 'Authorization': 'Bearer $token',
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode(cuerpo),
          )
          .timeout(const Duration(seconds: 90));
    } on SocketException {
      throw const AsistenteException('Sin conexión con el asistente. Revisa la red.');
    } on TimeoutException {
      throw const AsistenteException('El asistente tardó demasiado. Intenta de nuevo.');
    }
  }

  static String? _codigo(http.Response r) {
    try {
      return _codigoDe(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static String? _codigoDe(Map<String, dynamic>? json) => json?['codigo'] is String ? json!['codigo'] as String : null;

  /// Los datos de la PDA no cambian; se leen una vez. Si falla, se manda
  /// vacío: las métricas nunca bloquean al asistente.
  Future<Map<String, String>> _perfilSeguro() async {
    if (_perfilCache != null) return _perfilCache!;
    try {
      return _perfilCache = await _perfil();
    } catch (_) {
      return const {};
    }
  }

  /// Olvida el token y los datos guardados (al reiniciar la conversación,
  /// por si cambió el usuario de la sesión).
  void olvidarPerfil() {
    _perfilCache = null;
    _token = null;
    _expira = null;
  }

  /// Convierte la respuesta del proxy en [SalidaTurno] o en [AsistenteException].
  static SalidaTurno parsear(int status, String body) {
    Map<String, dynamic>? json;
    try {
      json = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {}
    final error = json?['error'] is String ? json!['error'] as String : null;

    if (status == 401) {
      throw const AsistenteException('La app no está autorizada para usar el asistente.');
    }
    if (status == 429 && json?['motivo'] is String) {
      final motivo = json!['motivo'] as String;
      throw AsistenteException(AsistenteException.textoTope(motivo, error), tope: motivo, reiniciar: motivo == 'conversacion');
    }
    if (status == 400 || status == 502) {
      throw AsistenteException(error ?? 'El asistente no pudo procesar la conversación.', reiniciar: true);
    }
    if (status >= 400 || json == null) {
      throw AsistenteException(error ?? 'El asistente respondió $status.');
    }
    return SalidaTurno(
      contenido: [
        for (final b in (json['content'] as List? ?? const []))
          if (b is Map) Map<String, dynamic>.from(b),
      ],
      stopReason: json['stop_reason'] as String?,
    );
  }

  /// El proxy acepta letras, números y `:._-`, hasta 64 caracteres.
  static String idSeguro(String id) {
    final limpio = id.replaceAll(RegExp(r'[^A-Za-z0-9:._-]'), '_');
    if (limpio.isEmpty) return 'sin-id';
    return limpio.length > 64 ? limpio.substring(0, 64) : limpio;
  }
}
