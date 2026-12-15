part of 'packing_pedido_list_bloc.dart';

enum ListaPackStatus { inicial, cargando, listo, error }

enum OrdenPedidosPack { prioridad, backorder, fecha, nombre, secuencia }

class PackingPedidoListState extends Equatable {
  final ListaPackStatus status;
  final List<PedidoPack> pedidos;
  final String query;

  /// Filtro por propietario (null = todos).
  final String? propietario;

  /// Solo los pedidos cuyo responsable es el usuario de la sesión.
  final bool soloMios;

  /// Criterios combinables de ordenamiento/filtro (null = no activo).
  /// true = ascendente / normal / sin backorder / menor secuencia / más antiguos / A-Z.
  /// false = descendente / alta prioridad / con backorder / mayor secuencia / más recientes / Z-A.
  final bool? ordenSecuencia;
  final bool? ordenPrioridad;
  final bool? ordenFecha;
  final bool? ordenNombre;
  final bool? ordenBackorder;

  final bool sincronizando;
  final bool needUpdateVersion;
  final ConfigPackingUsuario config;

  /// Pedido listo para abrir (asignado o con el inicio registrado): la UI
  /// navega al detalle cuando la operación 'abrir' termina en éxito.
  final PedidoPack? pedidoAbierto;
  final PackingOperacion operacion;

  const PackingPedidoListState({
    this.status = ListaPackStatus.inicial,
    this.pedidos = const [],
    this.query = '',
    this.propietario,
    this.soloMios = false,
    this.ordenSecuencia = true,
    this.ordenPrioridad = false,
    this.ordenFecha,
    this.ordenNombre,
    this.ordenBackorder,
    this.sincronizando = false,
    this.needUpdateVersion = false,
    this.config = const ConfigPackingUsuario(),
    this.pedidoAbierto,
    this.operacion = PackingOperacion.ninguna,
  });

  /// Compatibilidad con UI existente.
  OrdenPedidosPack get orden {
    if (ordenSecuencia != null) return OrdenPedidosPack.secuencia;
    if (ordenPrioridad != null) return OrdenPedidosPack.prioridad;
    if (ordenBackorder != null) return OrdenPedidosPack.backorder;
    if (ordenFecha != null) return OrdenPedidosPack.fecha;
    if (ordenNombre != null) return OrdenPedidosPack.nombre;
    return OrdenPedidosPack.prioridad;
  }

  bool get ascendente {
    if (ordenSecuencia != null) return ordenSecuencia!;
    if (ordenPrioridad != null) return ordenPrioridad!;
    if (ordenBackorder != null) return ordenBackorder!;
    if (ordenFecha != null) return ordenFecha!;
    if (ordenNombre != null) return ordenNombre!;
    return false;
  }

  /// Indica si hay al menos un filtro o criterio activo.
  bool get tieneFiltroActivo =>
      soloMios ||
      propietario != null ||
      ordenSecuencia != null ||
      ordenPrioridad != null ||
      ordenFecha != null ||
      ordenNombre != null ||
      ordenBackorder != null;

  /// Pedidos filtrados por [query] (sin tildes) y ordenados por los criterios combinados activos.
  List<PedidoPack> get visibles {
    final q = normalizar(query);
    final base = pedidos
        .where((p) => !p.isTerminate)
        .where((p) => propietario == null || p.propietario == propietario)
        .where((p) => !soloMios || p.responsableId == config.userId);

    final filtrados = q.isEmpty
        ? base.toList()
        : base.where((p) {
            return normalizar(p.name).contains(q) ||
                normalizar(p.referencia).contains(q) ||
                normalizar(p.contactoName).contains(q) ||
                normalizar(p.backorderName).contains(q) ||
                normalizar(p.placaWms).contains(q) ||
                normalizar(p.consolidadoWms).contains(q);
          }).toList();

    filtrados.sort((a, b) {
      // 1. Criterio de Secuencia WMS (si está activo)
      if (ordenSecuencia != null) {
        final sinA = a.secuenciaWms.trim().isEmpty;
        final sinB = b.secuenciaWms.trim().isEmpty;
        if (sinA != sinB) return sinA ? 1 : -1;
        if (!sinA && !sinB) {
          final c = _cmpSecuencia(a.secuenciaWms, b.secuenciaWms);
          if (c != 0) return ordenSecuencia! ? c : -c;
        }
      }

      // 2. Criterio de Backorder (si está activo)
      if (ordenBackorder != null) {
        final c = (a.tieneBackorder ? 1 : 0) - (b.tieneBackorder ? 1 : 0);
        if (c != 0) return ordenBackorder! ? c : -c;
      }

      // 3. Criterio de Prioridad (si está activo)
      if (ordenPrioridad != null) {
        final c = a.priority.compareTo(b.priority);
        if (c != 0) return ordenPrioridad! ? c : -c;
      }

      // 4. Criterio de Fecha (si está activo)
      if (ordenFecha != null) {
        final fA = a.fechaCreacion ?? DateTime(1900);
        final fB = b.fechaCreacion ?? DateTime(1900);
        final c = fA.compareTo(fB);
        if (c != 0) return ordenFecha! ? c : -c;
      }

      // 5. Criterio de Nombre (si está activo)
      if (ordenNombre != null) {
        final c = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        if (c != 0) return ordenNombre! ? c : -c;
      }

      // Desempate por defecto si ninguno de los activos diferenció los elementos:
      // Alta prioridad primero -> Menor secuencia -> Fecha más reciente
      if (ordenPrioridad == null) {
        final cPri = b.priority.compareTo(a.priority);
        if (cPri != 0) return cPri;
      }
      if (ordenSecuencia == null) {
        final sinA = a.secuenciaWms.trim().isEmpty;
        final sinB = b.secuenciaWms.trim().isEmpty;
        if (sinA != sinB) return sinA ? 1 : -1;
        if (!sinA && !sinB) {
          final cSeq = _cmpSecuencia(a.secuenciaWms, b.secuenciaWms);
          if (cSeq != 0) return cSeq;
        }
      }
      return (b.fechaCreacion ?? DateTime(1900)).compareTo(
        a.fechaCreacion ?? DateTime(1900),
      );
    });
    return filtrados;
  }

  /// Numérica cuando ambas lo son ('2' < '10'); si no, como texto.
  static int _cmpSecuencia(String a, String b) {
    final nA = num.tryParse(a.trim());
    final nB = num.tryParse(b.trim());
    if (nA != null && nB != null) return nA.compareTo(nB);
    return a.trim().compareTo(b.trim());
  }

  /// Propietarios de los pedidos activos, para el filtro.
  List<String> get propietarios =>
      (pedidos
          .where((p) => !p.isTerminate && p.propietario.isNotEmpty)
          .map((p) => p.propietario)
          .toSet()
          .toList()
        ..sort());

  static String normalizar(String s) {
    const tildes = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    return s.trim().toLowerCase().split('').map((c) => tildes[c] ?? c).join();
  }

  PackingPedidoListState copyWith({
    ListaPackStatus? status,
    List<PedidoPack>? pedidos,
    String? query,
    String? propietario,
    bool limpiarPropietario = false,
    bool? soloMios,
    bool? ordenSecuencia,
    bool limpiarOrdenSecuencia = false,
    bool? ordenPrioridad,
    bool limpiarOrdenPrioridad = false,
    bool? ordenFecha,
    bool limpiarOrdenFecha = false,
    bool? ordenNombre,
    bool limpiarOrdenNombre = false,
    bool? ordenBackorder,
    bool limpiarOrdenBackorder = false,
    bool? sincronizando,
    bool? needUpdateVersion,
    ConfigPackingUsuario? config,
    PedidoPack? pedidoAbierto,
    PackingOperacion? operacion,
  }) {
    return PackingPedidoListState(
      status: status ?? this.status,
      pedidos: pedidos ?? this.pedidos,
      query: query ?? this.query,
      propietario: limpiarPropietario
          ? null
          : (propietario ?? this.propietario),
      soloMios: soloMios ?? this.soloMios,
      ordenSecuencia: limpiarOrdenSecuencia
          ? null
          : (ordenSecuencia ?? this.ordenSecuencia),
      ordenPrioridad: limpiarOrdenPrioridad
          ? null
          : (ordenPrioridad ?? this.ordenPrioridad),
      ordenFecha: limpiarOrdenFecha ? null : (ordenFecha ?? this.ordenFecha),
      ordenNombre: limpiarOrdenNombre ? null : (ordenNombre ?? this.ordenNombre),
      ordenBackorder: limpiarOrdenBackorder
          ? null
          : (ordenBackorder ?? this.ordenBackorder),
      sincronizando: sincronizando ?? this.sincronizando,
      needUpdateVersion: needUpdateVersion ?? this.needUpdateVersion,
      config: config ?? this.config,
      pedidoAbierto: pedidoAbierto ?? this.pedidoAbierto,
      operacion: operacion ?? this.operacion,
    );
  }

  PackingPedidoListState resetFiltros() {
    return copyWith(
      limpiarPropietario: true,
      soloMios: false,
      limpiarOrdenSecuencia: true,
      limpiarOrdenPrioridad: true,
      limpiarOrdenFecha: true,
      limpiarOrdenNombre: true,
      limpiarOrdenBackorder: true,
    );
  }

  @override
  List<Object?> get props => [
    status,
    pedidos,
    query,
    propietario,
    soloMios,
    ordenSecuencia,
    ordenPrioridad,
    ordenFecha,
    ordenNombre,
    ordenBackorder,
    sincronizando,
    needUpdateVersion,
    config,
    pedidoAbierto,
    operacion,
  ];
}
