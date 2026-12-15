import 'package:wms_app/core/utils/prefs/pref_utils.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_tools_executor.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/ficha_resumen.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/solicitud_confirmacion.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_detail.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_pedido.dart';
import 'package:wms_app/features/expedition/domain/usecases/asignar_responsable_usecase.dart';
import 'package:wms_app/features/expedition/domain/usecases/confirmar_pedido_usecase.dart';
import 'package:wms_app/features/expedition/domain/usecases/fetch_expediciones_usecase.dart';
import 'package:wms_app/features/expedition/domain/usecases/get_expedicion_detail_usecase.dart';
import 'package:wms_app/features/expedition/domain/usecases/validar_multiple_usecase.dart';
import 'package:wms_app/injection_container.dart';

/// Expedición desde el asistente, con los mismos casos de uso de la
/// pantalla: validar paquetes o productos sueltos y confirmar (terminar) la
/// expedición con o sin backorder.
class AgenteExpedicion {
  static Map<String, dynamic> _error(String m) => {'error': AgenteToolsExecutor.sinOdoo(m)};

  static String _plano(String s) {
    const t = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n'};
    return s.toLowerCase().split('').map((c) => t[c] ?? c).join().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Expediciones pendientes que coinciden con [busqueda] por nombre, origen
  /// o cliente; si alguna coincide exacto por nombre u origen, solo esa.
  static List<ExpedicionPedido> buscar(List<ExpedicionPedido> lista, String busqueda) {
    final b = _plano(busqueda);
    if (b.isEmpty) return const [];
    final pendientes = lista.where((e) => e.isTerminated != true).toList();
    final exactos = pendientes
        .where((e) => _plano(e.nombre ?? '') == b || _plano(e.documentoOrigen ?? '') == b)
        .toList();
    if (exactos.isNotEmpty) return exactos;
    return pendientes
        .where((e) => [e.nombre, e.documentoOrigen, e.cliente].any((c) => _plano(c ?? '').contains(b)))
        .toList();
  }

  /// Elementos pendientes de [detail] cuyo nombre o código contiene alguno de
  /// [textos] (todos si [todos]).
  static ({List<int> paquetes, List<int> sueltos, List<String> nombres, List<String> sinCoincidir}) seleccion(
    ExpedicionDetail detail,
    List<String> textos, {
    bool todos = false,
  }) {
    final paquetes = <int>[];
    final sueltos = <int>[];
    final nombres = <String>[];
    final sinCoincidir = <String>[];
    if (todos) {
      for (final p in detail.paquetesPendientes) {
        if (p.packingId == null) continue;
        paquetes.add(p.packingId!);
        nombres.add(p.displayName);
      }
      for (final i in detail.itemsSueltosPendientes) {
        if (i.packingId == null) continue;
        sueltos.add(i.packingId!);
        nombres.add(i.displayName);
      }
      return (paquetes: paquetes, sueltos: sueltos, nombres: nombres, sinCoincidir: sinCoincidir);
    }
    for (final texto in textos) {
      final t = _plano(texto);
      if (t.isEmpty) continue;
      var hallado = false;
      for (final p in detail.paquetesPendientes) {
        final campos = [p.packageName, p.packingBarcode].map((c) => _plano(c ?? ''));
        if (p.packingId != null && !paquetes.contains(p.packingId) && campos.any((c) => c.isNotEmpty && (c == t || c.contains(t)))) {
          paquetes.add(p.packingId!);
          nombres.add(p.displayName);
          hallado = true;
        }
      }
      for (final i in detail.itemsSueltosPendientes) {
        final campos = [i.productName, i.productCode, i.barcode].map((c) => _plano(c ?? ''));
        if (i.packingId != null && !sueltos.contains(i.packingId) && campos.any((c) => c.isNotEmpty && (c == t || c.contains(t)))) {
          sueltos.add(i.packingId!);
          nombres.add(i.displayName);
          hallado = true;
        }
      }
      if (!hallado) sinCoincidir.add(texto);
    }
    return (paquetes: paquetes, sueltos: sueltos, nombres: nombres, sinCoincidir: sinCoincidir);
  }

  /// Busca la expedición (trae el listado del WMS) y revisa el responsable.
  /// Devuelve el pedido o la respuesta para el agente si no se puede seguir.
  Future<(ExpedicionPedido?, ResultadoHerramienta?, bool asignado)> _preparar(
    String busqueda,
    ConfirmarAccion confirmar,
    String accion,
  ) async {
    final r = await getIt<FetchExpedicionesUseCase>()(const FetchExpedicionesParams(isLoadinDialog: false));
    final lista = r.fold((f) => null, (ok) => ok.expediciones);
    if (lista == null) {
      return (null, ResultadoHerramienta(_error(r.fold((f) => f.message, (_) => ''))), false);
    }
    final hallados = buscar(lista, busqueda);
    if (hallados.isEmpty) {
      return (
        null,
        ResultadoHerramienta({
          'encontrados': 0,
          'nota': 'No está entre las expediciones pendientes de este usuario. Las terminadas no aparecen.',
        }),
        false,
      );
    }
    if (hallados.length > 1) {
      return (
        null,
        ResultadoHerramienta(
          {
            'encontrados': hallados.length,
            'expediciones': [for (final e in hallados.take(10)) {'documento': e.nombre, 'cliente': e.cliente}],
          },
          opciones: [
            for (final e in hallados.take(10))
              OpcionElegible(
                titulo: e.nombre ?? '(sin nombre)',
                detalle: e.cliente,
                mensaje: '$accion la expedición ${e.nombre}',
                tipo: TipoOpcion.modulo,
              ),
          ],
        ),
        false,
      );
    }
    final pedido = hallados.single;
    final usuarioId = await PrefUtils.getUserId();
    final responsable = pedido.responsableId;
    if (responsable != null && responsable > 0 && responsable != usuarioId) {
      return (
        null,
        ResultadoHerramienta({
          'bloqueado': true,
          'documento': pedido.nombre,
          'responsable': pedido.responsable ?? 'otro usuario',
          'nota': 'La expedición tiene como responsable a ${pedido.responsable ?? 'otro usuario'}. Solo el responsable puede trabajarla.',
        }),
        false,
      );
    }
    if (responsable == null || responsable <= 0) {
      final nombre = await PrefUtils.getUserName();
      final ok = await confirmar(SolicitudConfirmacion(
        titulo: 'Asignar responsable',
        subtitulo: pedido.nombre,
        filas: [FilaConfirmacion('Responsable', nombre.isEmpty ? 'Tú' : nombre, antes: 'Sin asignar')],
        aviso: 'La expedición no tiene responsable. ¿Quieres asignarte como responsable para continuar?',
        opciones: const [OpcionConfirmacion('asignar', 'Confirmar')],
        textoCancelar: 'No',
      ));
      if (!ok) {
        return (
          null,
          ResultadoHerramienta({
            'cancelado': true,
            'documento': pedido.nombre,
            'nota': 'El usuario no quiso asignarse como responsable; no se hizo nada.',
          }),
          false,
        );
      }
      final a = await getIt<AsignarResponsableUseCase>()(AsignarResponsableParams(expeditionId: pedido.expeditionId!));
      final error = a.fold((f) => f.message, (_) => null);
      if (error != null) return (null, ResultadoHerramienta(_error('$error No se hizo nada.')), false);
      return (pedido, null, true);
    }
    return (pedido, null, false);
  }

  Future<ExpedicionDetail?> _detalle(int id) async =>
      (await getIt<GetExpedicionDetailUseCase>()(GetExpedicionDetailParams(expeditionId: id))).fold((_) => null, (d) => d);

  /// Valida paquetes o productos sueltos (por nombre o código) o todos los
  /// pendientes. Sin [paquetes] ni [todos], devuelve los pendientes como botones.
  Future<ResultadoHerramienta> validar(Map<String, dynamic> a, ConfirmarAccion? confirmar) async {
    final busqueda = '${a['busqueda'] ?? ''}'.trim();
    if (busqueda.isEmpty) return ResultadoHerramienta(_error('Indica la expedición (consecutivo, origen o cliente).'));
    if (confirmar == null) return ResultadoHerramienta(_error('No se pudo pedir la confirmación.'));
    final (pedido, salida, asignado) = await _preparar(busqueda, confirmar, 'Valida paquetes de');
    if (pedido == null) return salida!;
    final detail = await _detalle(pedido.expeditionId!);
    if (detail == null) return ResultadoHerramienta(_error('No se encontró el detalle de la expedición.'));

    final textos = [for (final t in (a['paquetes'] is List ? a['paquetes'] as List : const [])) '$t'];
    final todos = a['todos'] == true;
    if (!todos && textos.isEmpty) {
      final pendientes = [
        for (final p in detail.paquetesPendientes) p.displayName,
        for (final i in detail.itemsSueltosPendientes) i.displayName,
      ];
      return ResultadoHerramienta(
        {
          'documento': pedido.nombre,
          'pendientes': pendientes.length,
          'listos': detail.paquetesListos.length + detail.itemsSueltosListos.length,
          if (asignado) 'se_asigno_responsable': true,
          'nota': pendientes.isEmpty
              ? 'No quedan paquetes ni productos por validar.'
              : 'La app muestra los pendientes como botones; pide que elija o que diga "todos".',
        },
        opciones: [
          for (final n in pendientes.take(12))
            OpcionElegible(titulo: n, mensaje: 'Valida $n de la expedición ${pedido.nombre}', tipo: TipoOpcion.codigo),
          if (pendientes.length > 1)
            OpcionElegible(titulo: 'Validar todos', detalle: '${pendientes.length} pendientes', mensaje: 'Valida todos los pendientes de la expedición ${pedido.nombre}', tipo: TipoOpcion.modulo),
        ],
      );
    }
    final sel = seleccion(detail, textos, todos: todos);
    if (sel.nombres.isEmpty) {
      return ResultadoHerramienta({
        'documento': pedido.nombre,
        'validados': 0,
        'nota': 'Ninguno de los nombres coincide con un paquete o producto pendiente: ${sel.sinCoincidir.join(', ')}.',
      });
    }
    final ok = await confirmar(SolicitudConfirmacion(
      titulo: 'Validar en expedición',
      subtitulo: pedido.nombre,
      filas: [
        FilaConfirmacion('Paquetes', '${sel.paquetes.length}'),
        FilaConfirmacion('Productos sueltos', '${sel.sueltos.length}'),
      ],
      tituloItems: 'Se marcarán como listos',
      items: [for (final n in sel.nombres) ItemDetalle(n, const [])],
      aviso: sel.sinCoincidir.isEmpty ? null : 'No se encontraron: ${sel.sinCoincidir.join(', ')}.',
      opciones: const [OpcionConfirmacion('validar', 'Validar')],
    ));
    if (!ok) return ResultadoHerramienta({'cancelado': true, 'documento': pedido.nombre});
    final r = await getIt<ValidarMultipleUseCase>()(ValidarMultipleParams(
      expeditionId: pedido.expeditionId!,
      packingIdsPaquetes: sel.paquetes,
      packingIdsItemsSueltos: sel.sueltos,
    ));
    final error = r.fold((f) => f.message, (_) => null);
    if (error != null) return ResultadoHerramienta(_error('No se validó: $error'));
    final despues = await _detalle(pedido.expeditionId!);
    return ResultadoHerramienta({
      'validados': sel.nombres.length,
      'documento': pedido.nombre,
      if (asignado) 'se_asigno_responsable': true,
      if (despues != null) 'pendientes_restantes': despues.paquetesPendientes.length + despues.itemsSueltosPendientes.length,
      if (despues?.tienePendientesDeSync == true)
        'sin_conexion': 'Quedó guardado en el equipo y se enviará al WMS al volver la conexión.',
      if (sel.sinCoincidir.isNotEmpty) 'no_encontrados': sel.sinCoincidir,
    });
  }

  /// Confirma (termina) la expedición con lo que está en "Listo".
  Future<ResultadoHerramienta> terminar(Map<String, dynamic> a, ConfirmarAccion? confirmar) async {
    final busqueda = '${a['busqueda'] ?? ''}'.trim();
    if (busqueda.isEmpty) return ResultadoHerramienta(_error('Indica la expedición (consecutivo, origen o cliente).'));
    if (confirmar == null) return ResultadoHerramienta(_error('No se pudo pedir la confirmación.'));
    final (pedido, salida, asignado) = await _preparar(busqueda, confirmar, 'Termina');
    if (pedido == null) return salida!;
    final detail = await _detalle(pedido.expeditionId!);
    if (detail == null) return ResultadoHerramienta(_error('No se encontró el detalle de la expedición.'));
    final s = planTerminar(detail);
    if (s.motivo != null) {
      return ResultadoHerramienta({'documento': pedido.nombre, 'no_se_puede': s.motivo, if (asignado) 'se_asigno_responsable': true});
    }
    if (!await confirmar(s.solicitud!)) {
      return ResultadoHerramienta({'cancelado': true, 'documento': pedido.nombre});
    }
    final backorder = s.solicitud!.eleccion.opcion == 'backorder';
    var r = await getIt<ConfirmarPedidoUseCase>()(
        ConfirmarPedidoParams(expeditionId: pedido.expeditionId!, crearBackorder: backorder));
    String? error = r.fold<String?>((f) => f.message, (_) => null);
    if (error != null && error.contains('expiry.picking.confirmation')) {
      final forzar = await confirmar(SolicitudConfirmacion(
        titulo: 'Productos vencidos',
        subtitulo: pedido.nombre,
        filas: const [],
        aviso: 'Hay productos con la fecha de vencimiento superada. ¿Confirmar la expedición igual?',
        opciones: const [OpcionConfirmacion('forzar', 'Confirmar igual')],
      ));
      if (!forzar) {
        return ResultadoHerramienta({
          'cancelado': true,
          'documento': pedido.nombre,
          'nota': 'Tiene productos vencidos y el usuario no quiso confirmar igual.',
        });
      }
      r = await getIt<ConfirmarPedidoUseCase>()(ConfirmarPedidoParams(
          expeditionId: pedido.expeditionId!, crearBackorder: backorder, forzarVencidos: true));
      error = r.fold<String?>((f) => f.message, (_) => null);
    }
    if (error != null) return ResultadoHerramienta(_error('${error.replaceAll('expiry.picking.confirmation', '').trim()} No se confirmó.'));
    return ResultadoHerramienta({
      'terminada': true,
      'documento': pedido.nombre,
      'backorder': backorder,
      if (asignado) 'se_asigno_responsable': true,
    });
  }

  /// Si se puede confirmar y la tarjeta (con backorder si quedan pendientes).
  static ({String? motivo, SolicitudConfirmacion? solicitud}) planTerminar(ExpedicionDetail d) {
    if (d.paquetesListos.isEmpty && d.itemsSueltosListos.isEmpty) {
      return (motivo: 'No hay paquetes ni productos en "Listo" para confirmar. Primero hay que validarlos.', solicitud: null);
    }
    if (d.tienePendientesDeSync) {
      return (
        motivo: 'Hay validaciones hechas sin conexión que no han llegado al WMS. Se envían solas al volver la red; después se puede confirmar.',
        solicitud: null,
      );
    }
    final pendP = d.paquetesPendientes.length;
    final pendS = d.itemsSueltosPendientes.length;
    final hayPendientes = pendP + pendS > 0;
    return (
      motivo: null,
      solicitud: SolicitudConfirmacion(
        titulo: 'Confirmar expedición',
        subtitulo: d.pedido.nombre,
        filas: [
          if (d.pedido.cliente != null) FilaConfirmacion('Cliente', d.pedido.cliente!),
          FilaConfirmacion('Listos', '${d.paquetesListos.length} paquete(s) · ${d.itemsSueltosListos.length} suelto(s)'),
          if (hayPendientes) FilaConfirmacion('Pendientes', '$pendP paquete(s) · $pendS suelto(s)'),
        ],
        aviso: hayPendientes
            ? 'Quedan pendientes en "Por hacer": puedes crear una backorder con lo pendiente o confirmar sin backorder para descartarlo.'
            : null,
        opciones: hayPendientes
            ? const [
                OpcionConfirmacion('backorder', 'Confirmar con backorder'),
                OpcionConfirmacion('sin_backorder', 'Confirmar sin backorder', principal: false),
              ]
            : const [OpcionConfirmacion('confirmar', 'Confirmar')],
      ),
    );
  }

  // ── Consultar ─────────────────────────────────────────────────────────────

  static const porPagina = 10;

  /// Avance de una expedición: paquetes e ítems sueltos validados / total.
  static ({int hechos, int total, int? porcentaje}) avance(ExpedicionPedido e) {
    final hechos = e.itemsPackValidados.length + e.itemsValidados.length;
    final total = hechos + e.itemsPackPendientes.length + e.itemsPendientes.length;
    return (hechos: hechos, total: total, porcentaje: total == 0 ? null : (hechos * 100 / total).round());
  }

  static String _estadoAvance(ExpedicionPedido e) {
    final a = avance(e);
    if (a.total > 0 && a.hechos == a.total) return 'lista_para_confirmar';
    if (a.hechos > 0) return 'en_proceso';
    return 'sin_empezar';
  }

  /// Aplica los filtros de la herramienta `expediciones` y el orden.
  static List<ExpedicionPedido> filtrar(List<ExpedicionPedido> lista, Map<String, dynamic> a, int usuarioId) {
    bool contiene(String? campo, String? filtro) =>
        filtro == null || filtro.trim().isEmpty || _plano(campo ?? '').contains(_plano(filtro));
    String? txt(String k) => a[k] == null ? null : '${a[k]}';
    final texto = txt('texto');
    var r = lista.where((e) => e.isTerminated != true).toList();
    if (texto != null && texto.trim().isNotEmpty) r = buscar(r, texto);
    final resp = txt('responsable') ?? 'todas';
    r = r.where((e) {
      final id = e.responsableId ?? 0;
      return switch (resp) {
        'mias' => id == usuarioId,
        'sin_asignar' => id <= 0,
        'usuario' => id > 0 && contiene(e.responsable, txt('usuario')),
        _ => true,
      };
    }).where((e) =>
        contiene(e.cliente, txt('cliente')) &&
        contiene(e.propietario, txt('propietario')) &&
        contiene(e.zonaEntrega, txt('zona')) &&
        contiene(e.secuenciaWms, txt('secuencia')) &&
        contiene(e.placaWms, txt('placa')) &&
        (txt('estado') == null || _estadoAvance(e) == txt('estado'))).toList();
    switch (txt('orden')) {
      case 'fecha':
        r.sort((x, y) => (y.fecha ?? DateTime(0)).compareTo(x.fecha ?? DateTime(0)));
      case 'avance':
        r.sort((x, y) => (avance(y).porcentaje ?? 0).compareTo(avance(x).porcentaje ?? 0));
      case 'secuencia':
        r.sort((x, y) => (int.tryParse(x.secuenciaWms ?? '') ?? 1 << 30).compareTo(int.tryParse(y.secuenciaWms ?? '') ?? 1 << 30));
    }
    return r;
  }

  static Map<String, dynamic> _resumen(ExpedicionPedido e) {
    final av = avance(e);
    return {
      'documento': e.nombre,
      if (e.cliente != null) 'cliente': e.cliente,
      if (e.documentoOrigen != null) 'origen': e.documentoOrigen,
      'responsable': (e.responsableId ?? 0) > 0 ? e.responsable : 'sin asignar',
      'avance': '${av.hechos}/${av.total}',
      if (av.porcentaje != null) 'avance_porcentaje': av.porcentaje,
      if (e.zonaEntrega != null) 'zona': e.zonaEntrega,
      if (e.secuenciaWms != null) 'secuencia': e.secuenciaWms,
    };
  }

  /// Lista filtrada (con avance, 10 por página) o el detalle si [a.detalle]
  /// o si la búsqueda deja una sola.
  static ResultadoHerramienta consultar(List<ExpedicionPedido> lista, Map<String, dynamic> a, int usuarioId) {
    final hallados = filtrar(lista, a, usuarioId);
    final texto = '${a['texto'] ?? ''}'.trim();
    if (hallados.length == 1 && (a['detalle'] == true || texto.isNotEmpty)) return detalle(hallados.single);
    if (hallados.isEmpty) {
      return ResultadoHerramienta({
        'total': 0,
        'pendientes_en_total': lista.where((e) => e.isTerminated != true).length,
        'nota': 'Ninguna expedición pendiente cumple los filtros. Las terminadas no aparecen.',
      });
    }
    final paginas = (hallados.length + porPagina - 1) ~/ porPagina;
    final p = ((a['pagina'] as num?)?.toInt() ?? 1).clamp(1, paginas);
    final desde = (p - 1) * porPagina;
    final hasta = (desde + porPagina).clamp(0, hallados.length);
    final vista = hallados.sublist(desde, hasta);
    final restantes = hallados.length - hasta;
    final estados = <String, int>{};
    for (final e in hallados) {
      estados.update(_estadoAvance(e), (n) => n + 1, ifAbsent: () => 1);
    }
    final filtros = {
      for (final k in ['texto', 'responsable', 'usuario', 'cliente', 'propietario', 'zona', 'secuencia', 'placa', 'estado', 'orden'])
        if (a[k] != null && '${a[k]}'.trim().isNotEmpty) k: a[k],
    };
    final filtrosTexto = filtros.entries.map((e) => '${e.key}: ${e.value}').join(', ');
    return ResultadoHerramienta(
      {
        'total': hallados.length,
        'por_estado': estados,
        'pagina': p,
        'paginas': paginas,
        if (restantes > 0) 'restantes': restantes,
        'expediciones': [for (final e in vista) _resumen(e)],
        'nota': 'La app muestra la lista con su avance; no la repitas completa: da el total y lo más relevante.',
      },
      opciones: [
        for (final e in vista)
          OpcionElegible(
            titulo: e.nombre ?? '(sin nombre)',
            detalle: [
              e.cliente,
              '${avance(e).hechos}/${avance(e).total}',
              (e.responsableId ?? 0) > 0 ? e.responsable : 'Sin asignar',
            ].whereType<String>().join(' · '),
            mensaje: 'Detalle de la expedición ${e.nombre}',
            tipo: TipoOpcion.pedido,
            avance: avance(e).porcentaje?.toDouble(),
          ),
        if (restantes > 0)
          OpcionElegible(
            titulo: 'Ver más ($restantes restantes)',
            mensaje: 'Expediciones${filtrosTexto.isEmpty ? '' : ' ($filtrosTexto)'}, página ${p + 1}',
            tipo: TipoOpcion.verMas,
          ),
      ],
    );
  }

  static ResultadoHerramienta detalle(ExpedicionPedido e) {
    final av = avance(e);
    final asignada = (e.responsableId ?? 0) > 0;
    return ResultadoHerramienta(
      {
        ..._resumen(e),
        'estado_avance': _estadoAvance(e),
        'paquetes_listos': e.itemsPackValidados.length,
        'paquetes_pendientes': [for (final p in e.itemsPackPendientes.take(20)) p.displayName],
        'sueltos_listos': e.itemsValidados.length,
        'sueltos_pendientes': [for (final i in e.itemsPendientes.take(20)) i.displayName],
        if (e.totalPeso != null) 'peso': e.totalPeso,
        if (e.placaWms != null) 'placa': e.placaWms,
        if (e.propietario != null) 'propietario': e.propietario,
        if (e.observacion != null && e.observacion!.trim().isNotEmpty) 'observacion': e.observacion,
        if (e.backorderName != null) 'backorder_de': e.backorderName,
        'nota': 'La app muestra la ficha con botones para validar, confirmar y abrir; no listes todo, resume.',
      },
      ficha: FichaResumen(
        tipo: TipoFicha.documento,
        titulo: e.nombre ?? 'Expedición',
        etiqueta: av.total == 0 ? null : 'Avance ${av.hechos}/${av.total} (${av.porcentaje}%)',
        lineas: [
          if (e.cliente != null) 'Cliente: ${e.cliente}',
          if (e.documentoOrigen != null) 'Origen: ${e.documentoOrigen}',
          'Responsable: ${asignada ? e.responsable : 'sin asignar'}',
          if (e.zonaEntrega != null) 'Zona: ${e.zonaEntrega}',
          if (e.secuenciaWms != null || e.placaWms != null)
            [if (e.secuenciaWms != null) 'Secuencia ${e.secuenciaWms}', if (e.placaWms != null) 'Placa ${e.placaWms}'].join(' · '),
          'Paquetes: ${e.itemsPackValidados.length} listos · ${e.itemsPackPendientes.length} por hacer',
          'Sueltos: ${e.itemsValidados.length} listos · ${e.itemsPendientes.length} por hacer',
          if (e.totalPeso != null) 'Peso: ${e.totalPeso} kg',
          if (e.observacion != null && e.observacion!.trim().isNotEmpty) 'Observación: ${e.observacion}',
        ],
        items: [
          for (final p in e.itemsPackPendientes) ItemDetalle(p.displayName, ['Paquete · por hacer']),
          for (final i in e.itemsPendientes)
            ItemDetalle(i.displayName, ['Suelto · por hacer'], cantidad: i.quantity == null ? null : '${i.quantity} ${i.uom ?? ''}'.trim()),
        ],
      ),
      opciones: [
        if (e.itemsPackPendientes.isNotEmpty || e.itemsPendientes.isNotEmpty)
          OpcionElegible(titulo: 'Validar pendientes', mensaje: 'Valida paquetes de la expedición ${e.nombre}', tipo: TipoOpcion.modulo),
        if (e.itemsPackValidados.isNotEmpty || e.itemsValidados.isNotEmpty)
          OpcionElegible(titulo: 'Confirmar expedición', mensaje: 'Termina la expedición ${e.nombre}', tipo: TipoOpcion.modulo),
        OpcionElegible(titulo: 'Abrir en Expedición', mensaje: 'Abre la expedición ${e.nombre} en su pantalla', tipo: TipoOpcion.abrir),
      ],
    );
  }

  /// Herramienta `expediciones`: trae el listado del WMS y filtra.
  Future<ResultadoHerramienta> expediciones(Map<String, dynamic> a) async {
    final r = await getIt<FetchExpedicionesUseCase>()(const FetchExpedicionesParams(isLoadinDialog: false));
    final lista = r.fold((_) => null, (ok) => ok.expediciones);
    if (lista == null) return ResultadoHerramienta(_error(r.fold((f) => f.message, (_) => '')));
    return consultar(lista, a, await PrefUtils.getUserId());
  }
}
