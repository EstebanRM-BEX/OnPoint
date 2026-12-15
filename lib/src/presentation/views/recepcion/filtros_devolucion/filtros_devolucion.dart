/// Búsqueda, filtros y orden de las listas de devoluciones (individual y
/// batch), con los mismos criterios que la lista de packing por pedido.
library;

enum OrdenDevolucion { prioridad, fecha, nombre, backorder }

/// Filtros y criterios combinables (null = criterio inactivo).
class FiltrosDevolucion {
  /// false = alta primero.
  final bool? ordenPrioridad;

  /// false = más recientes primero.
  final bool? ordenFecha;

  /// true = A → Z.
  final bool? ordenNombre;

  /// false = con backorder primero.
  final bool? ordenBackorder;

  /// null = todos.
  final String? propietario;

  /// Solo las devoluciones cuyo responsable es el usuario de la sesión.
  final bool soloMias;

  /// Por defecto: prioridad alta primero.
  const FiltrosDevolucion({
    this.ordenPrioridad = false,
    this.ordenFecha,
    this.ordenNombre,
    this.ordenBackorder,
    this.propietario,
    this.soloMias = false,
  });

  /// Sin ningún criterio ni filtro ("Limpiar filtros").
  static const ninguno = FiltrosDevolucion(ordenPrioridad: null);

  bool get activo =>
      soloMias ||
      propietario != null ||
      OrdenDevolucion.values.any((o) => orden(o) != null);

  bool? orden(OrdenDevolucion criterio) => switch (criterio) {
    OrdenDevolucion.prioridad => ordenPrioridad,
    OrdenDevolucion.fecha => ordenFecha,
    OrdenDevolucion.nombre => ordenNombre,
    OrdenDevolucion.backorder => ordenBackorder,
  };

  /// Activa el criterio; si ya estaba en ese sentido, lo quita.
  FiltrosDevolucion alternarOrden(OrdenDevolucion criterio, bool ascendente) {
    bool? valor(OrdenDevolucion o) {
      if (o != criterio) return orden(o);
      return orden(o) == ascendente ? null : ascendente;
    }

    return FiltrosDevolucion(
      ordenPrioridad: valor(OrdenDevolucion.prioridad),
      ordenFecha: valor(OrdenDevolucion.fecha),
      ordenNombre: valor(OrdenDevolucion.nombre),
      ordenBackorder: valor(OrdenDevolucion.backorder),
      propietario: propietario,
      soloMias: soloMias,
    );
  }

  FiltrosDevolucion conPropietario(String? valor) => FiltrosDevolucion(
    ordenPrioridad: ordenPrioridad,
    ordenFecha: ordenFecha,
    ordenNombre: ordenNombre,
    ordenBackorder: ordenBackorder,
    propietario: valor,
    soloMias: soloMias,
  );

  FiltrosDevolucion alternarSoloMias() => FiltrosDevolucion(
    ordenPrioridad: ordenPrioridad,
    ordenFecha: ordenFecha,
    ordenNombre: ordenNombre,
    ordenBackorder: ordenBackorder,
    propietario: propietario,
    soloMias: !soloMias,
  );
}

/// Datos de una devolución que usan la búsqueda, los filtros y el escáner.
class DatosDevolucion {
  final String nombre;
  final String propietario;

  /// '1' = alta; cualquier otro valor = normal.
  final String prioridad;
  final DateTime? fecha;
  final int responsableId;
  final bool tieneBackorder;

  /// Códigos que, escaneados, abren la devolución (además del nombre).
  final List<String> escaneables;

  /// Textos adicionales donde busca el buscador.
  final List<String> buscables;

  const DatosDevolucion({
    required this.nombre,
    this.propietario = '',
    this.prioridad = '0',
    this.fecha,
    this.responsableId = 0,
    this.tieneBackorder = false,
    this.escaneables = const [],
    this.buscables = const [],
  });
}

typedef LeerDatosDevolucion<T> = DatosDevolucion Function(T devolucion);

/// Minúsculas y sin tildes.
String normalizarTexto(String texto) {
  const tildes = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };
  return texto.trim().toLowerCase().split('').map((c) => tildes[c] ?? c).join();
}

List<T> buscarDevoluciones<T>(
  Iterable<T> devoluciones,
  String query,
  LeerDatosDevolucion<T> leer,
) {
  final q = normalizarTexto(query);
  if (q.isEmpty) return devoluciones.toList();
  return devoluciones.where((d) {
    final datos = leer(d);
    return [
      datos.nombre,
      datos.propietario,
      ...datos.escaneables,
      ...datos.buscables,
    ].any((texto) => normalizarTexto(texto).contains(q));
  }).toList();
}

/// Aplica los filtros y ordena. Orden de los criterios: backorder, prioridad,
/// fecha y nombre; los empates quedan por prioridad alta y fecha más reciente.
List<T> filtrarYOrdenarDevoluciones<T>(
  Iterable<T> devoluciones, {
  required FiltrosDevolucion filtros,
  required int userId,
  required LeerDatosDevolucion<T> leer,
}) {
  final filas = [for (final d in devoluciones) (d, leer(d))].where((fila) {
    final datos = fila.$2;
    if (filtros.propietario != null &&
        datos.propietario != filtros.propietario) {
      return false;
    }
    // Sin usuario conocido no hay "mías": 0 es "sin responsable".
    if (filtros.soloMias && (userId <= 0 || datos.responsableId != userId)) {
      return false;
    }
    return true;
  }).toList();

  int rango(DatosDevolucion d) => d.prioridad == '1' ? 1 : 0;
  DateTime fecha(DatosDevolucion d) => d.fecha ?? DateTime(1900);
  int sentido(int comparacion, bool ascendente) =>
      ascendente ? comparacion : -comparacion;

  filas.sort((filaA, filaB) {
    final a = filaA.$2;
    final b = filaB.$2;

    final backorder = filtros.ordenBackorder;
    if (backorder != null) {
      final c = (a.tieneBackorder ? 1 : 0) - (b.tieneBackorder ? 1 : 0);
      if (c != 0) return sentido(c, backorder);
    }

    final prioridad = filtros.ordenPrioridad;
    if (prioridad != null) {
      final c = rango(a).compareTo(rango(b));
      if (c != 0) return sentido(c, prioridad);
    }

    final porFecha = filtros.ordenFecha;
    if (porFecha != null) {
      final c = fecha(a).compareTo(fecha(b));
      if (c != 0) return sentido(c, porFecha);
    }

    final porNombre = filtros.ordenNombre;
    if (porNombre != null) {
      final c = normalizarTexto(a.nombre).compareTo(normalizarTexto(b.nombre));
      if (c != 0) return sentido(c, porNombre);
    }

    if (prioridad == null) {
      final c = rango(b).compareTo(rango(a));
      if (c != 0) return c;
    }
    final c = fecha(b).compareTo(fecha(a));
    if (c != 0) return c;
    return a.nombre.compareTo(b.nombre);
  });

  return [for (final fila in filas) fila.$1];
}

/// Propietarios presentes en la lista, para el filtro.
List<String> propietariosDe<T>(
  Iterable<T> devoluciones,
  LeerDatosDevolucion<T> leer,
) =>
    devoluciones
        .map((d) => leer(d).propietario)
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

/// Devoluciones que corresponden a un código escaneado. El nombre manda; si no
/// coincide ninguno, se miran los demás códigos (que pueden repetirse entre
/// varias devoluciones, p. ej. una misma orden de compra).
List<T> coincidenciasDeEscaneo<T>(
  Iterable<T> devoluciones,
  String valor,
  LeerDatosDevolucion<T> leer,
) {
  final v = valor.trim().toLowerCase();
  if (v.isEmpty) return const [];
  bool igual(String texto) => texto.trim().toLowerCase() == v;

  final porNombre = devoluciones.where((d) => igual(leer(d).nombre)).toList();
  if (porNombre.isNotEmpty) return porNombre;
  return devoluciones.where((d) => leer(d).escaneables.any(igual)).toList();
}
