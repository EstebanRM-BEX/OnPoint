import 'package:wms_app/features/info_rapida/domain/entities/info_rapida.dart';

/// Ubicación con stock del producto, agrupada (puede tener varios lotes).
class CandidataCercana {
  final int id;
  final String nombre;
  final double disponible;
  final String? unidad;
  final List<UbicacionProducto> lineas;
  const CandidataCercana({
    required this.id,
    required this.nombre,
    required this.disponible,
    this.unidad,
    this.lineas = const [],
  });
}

/// Ordena ubicaciones por cercanía a otra, solo por el nombre.
///
/// "M0/Existencias/R02N04P06" se lee como ruta padre ("M0/Existencias") y
/// código ("R02N04P06" → R=2, N=4, P=6). Va primero lo que comparte la ruta
/// padre; dentro de ella, la diferencia en cada número en el orden en que
/// aparecen (primero R, luego N, luego P). Los nombres que no siguen el
/// mismo patrón van al final, por nombre.
class UbicacionCercana {
  static final _grupo = RegExp(r'([A-Za-z]+)(\d+)');

  static String _padre(String nombre) {
    final i = nombre.lastIndexOf('/');
    return i < 0 ? '' : nombre.substring(0, i).trim().toLowerCase();
  }

  static String _codigo(String nombre) => nombre.split('/').last.trim();

  /// [(letras, número)] del código, o null si no tiene el patrón completo.
  static List<(String, int)>? partes(String nombre) {
    final c = _codigo(nombre);
    final grupos = _grupo.allMatches(c).toList();
    if (grupos.isEmpty || grupos.map((m) => m.group(0)).join() != c) return null;
    return [for (final m in grupos) (m.group(1)!.toUpperCase(), int.parse(m.group(2)!))];
  }

  /// Distancia como lista para comparar en orden; null = no comparable.
  static List<int>? distancia(String origen, String destino) {
    final a = partes(origen), b = partes(destino);
    if (a == null || b == null || a.length != b.length) return null;
    for (var i = 0; i < a.length; i++) {
      if (a[i].$1 != b[i].$1) return null;
    }
    return [
      _padre(origen) == _padre(destino) ? 0 : 1,
      for (var i = 0; i < a.length; i++) (a[i].$2 - b[i].$2).abs(),
    ];
  }

  static int _comparar(List<int>? x, List<int>? y) {
    if (x == null && y == null) return 0;
    if (x == null) return 1;
    if (y == null) return -1;
    for (var i = 0; i < x.length; i++) {
      final c = x[i].compareTo(y[i]);
      if (c != 0) return c;
    }
    return 0;
  }

  /// Ubicaciones con disponible > 0 en [almacenId] (null = todas), de la
  /// más cercana a la más lejana de [origen].
  static List<CandidataCercana> ordenar(String origen, int? almacenId, List<UbicacionProducto> ubicaciones) {
    final porId = <int, List<UbicacionProducto>>{};
    for (final u in ubicaciones) {
      if (u.cantidadMano <= 0) continue;
      if (almacenId != null && u.idAlmacen != null && u.idAlmacen != almacenId) continue;
      porId.putIfAbsent(u.idUbicacion, () => []).add(u);
    }
    final lista = [
      for (final e in porId.entries)
        CandidataCercana(
          id: e.key,
          nombre: e.value.first.ubicacion,
          disponible: e.value.fold(0.0, (s, u) => s + u.cantidadMano),
          unidad: e.value.first.unidadMedida,
          lineas: e.value,
        ),
    ];
    final dist = {for (final c in lista) c.id: distancia(origen, c.nombre)};
    lista.sort((a, b) {
      final c = _comparar(dist[a.id], dist[b.id]);
      return c != 0 ? c : a.nombre.compareTo(b.nombre);
    });
    return lista;
  }
}
