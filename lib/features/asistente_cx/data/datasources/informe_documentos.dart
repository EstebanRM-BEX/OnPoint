import 'package:wms_app/features/asistente_cx/data/datasources/documentos_operacion.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/informe_operacion.dart';
import 'package:wms_app/features/info_rapida/presentation/utils/info_rapida_format.dart';

/// Arma el informe de uno o varios documentos de operación a partir de los
/// listados (solo pendientes): avance y estado, cantidades pedidas contra
/// hechas, tiempos y responsables, y novedades.
class InformeDocumentos {
  const InformeDocumentos._();

  static const _maxBarras = 6;

  static num? _n(dynamic v) => DocumentosOperacion.numero(v);
  static String _t(dynamic v) => DocumentosOperacion.texto(v);

  static num _pedida(Map l) =>
      _n(l['quantity_ordered']) ??
      _n(l['quantity_to_receive']) ??
      _n(l['quantity_to_transfer']) ??
      _n(l['quantity']) ??
      _n(l['cantidad']) ??
      0;

  static num _hecha(Map l) =>
      _n(l['quantity_done']) ??
      _n(l['quantity_separate']) ??
      _n(l['cantidad_separada']) ??
      _n(l['quantity_counted']) ??
      0;

  static String? _novedad(Map l) {
    for (final c in ['novedad', 'observacion', 'observation']) {
      final t = _t(l[c]);
      if (t.isNotEmpty && t.toLowerCase() != 'sin novedad') return t;
    }
    return null;
  }

  static DateTime? _fecha(String? s) => DocumentosOperacion.fecha(s);

  static String duracion(Duration d) => DocumentosOperacion.duracion(d);

  static String _pct(num v) => '${formatCantidad(double.parse(v.toStringAsFixed(1)))} %';

  /// Barras ordenadas de mayor a menor con las [_maxBarras] primeras.
  static List<BarraInforme> _conteo(Map<String, int> c) {
    final orden = c.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maximo = orden.isEmpty ? 1.0 : orden.first.value.toDouble();
    return [
      for (final e in orden.take(_maxBarras)) BarraInforme(e.key, e.value.toDouble(), maximo, detalle: '${e.value}'),
    ];
  }

  /// Respuesta para el agente y el informe para el chat.
  static ({Map<String, dynamic> respuesta, InformeOperacion informe}) armar(
    String clave,
    List<Map<String, dynamic>> docs, {
    String filtro = '',
  }) {
    final tipo = DocumentosOperacion.tipos[clave]!;
    final resumenes = [for (final d in docs) DocumentosOperacion.resumen(clave, d)];

    // Cantidades por producto (sumadas entre documentos).
    final pedida = <String, num>{};
    final hecha = <String, num>{};
    final novedades = <String, int>{};
    var lineasConNovedad = 0;
    for (final d in docs) {
      for (final l in DocumentosOperacion.lineasDe(clave, d)) {
        final nombre = _t(l['product_name']).isNotEmpty ? _t(l['product_name']) : _t(l['producto']);
        if (nombre.isNotEmpty) {
          pedida[nombre] = (pedida[nombre] ?? 0) + _pedida(l);
          hecha[nombre] = (hecha[nombre] ?? 0) + _hecha(l);
        }
        final nov = _novedad(l);
        if (nov != null) {
          lineasConNovedad++;
          novedades[nov] = (novedades[nov] ?? 0) + 1;
        }
      }
    }
    final pedidaTotal = pedida.values.fold<num>(0, (a, b) => a + b);
    final hechaTotal = hecha.values.fold<num>(0, (a, b) => a + b);
    final faltantes = [
      for (final p in pedida.keys)
        if (pedida[p]! - (hecha[p] ?? 0) > 0) (producto: p, falta: pedida[p]! - (hecha[p] ?? 0)),
    ]..sort((a, b) => b.falta.compareTo(a.falta));
    final productos = pedida.keys.toList()..sort((a, b) => pedida[b]!.compareTo(pedida[a]!));
    final barrasCantidades = [
      for (final p in productos.take(_maxBarras))
        BarraInforme(
          p,
          (hecha[p] ?? 0).toDouble(),
          pedida[p]!.toDouble(),
          detalle: '${formatCantidad(hecha[p] ?? 0)}/${formatCantidad(pedida[p]!)}',
        ),
    ];

    // Avance total.
    final total = resumenes.fold<int>(0, (a, r) => a + ((r['total'] as int?) ?? 0));
    final procesadas = resumenes.fold<int>(0, (a, r) => a + ((r['procesadas'] as int?) ?? 0));
    final unidad = resumenes.isEmpty ? 'líneas' : '${resumenes.first['unidad']}';
    double? avance;
    if (resumenes.length == 1 && resumenes.first['avance_porcentaje'] != null) {
      avance = (resumenes.first['avance_porcentaje'] as num).toDouble();
    } else if (total > 0) {
      avance = procesadas * 100 / total;
    }

    // Tiempos.
    final duraciones = <Duration>[];
    for (final r in resumenes) {
      final i = _fecha(r['inicio'] as String?);
      final f = _fecha(r['fin'] as String?);
      if (i != null && f != null && f.isAfter(i)) duraciones.add(f.difference(i));
    }
    final promedio = duraciones.isEmpty
        ? null
        : Duration(seconds: duraciones.fold<int>(0, (a, d) => a + d.inSeconds) ~/ duraciones.length);

    final secciones = <SeccionInforme>[];
    final indicadores = <IndicadorInforme>[];
    final respuesta = <String, dynamic>{
      'tipo': tipo.nombre,
      'documentos': docs.length,
      if (filtro.isNotEmpty) 'filtro': filtro,
      if (total > 0) 'lineas_total': total,
      if (total > 0) 'lineas_procesadas': procesadas,
      'unidad': unidad,
      if (avance != null) 'avance_porcentaje': double.parse(avance.toStringAsFixed(1)),
      if (pedidaTotal > 0) 'cantidad_pedida': pedidaTotal,
      if (pedidaTotal > 0) 'cantidad_hecha': hechaTotal,
      if (faltantes.isNotEmpty) 'productos_con_faltante': faltantes.length,
      if (faltantes.isNotEmpty)
        'mayores_faltantes': [for (final f in faltantes.take(5)) {'producto': f.producto, 'falta': f.falta}],
      'lineas_con_novedad': lineasConNovedad,
      if (novedades.isNotEmpty)
        'novedades': [
          for (final b in _conteo(novedades)) {'novedad': b.etiqueta, 'lineas': b.valor.toInt()},
        ],
    };

    if (docs.length == 1) {
      final r = resumenes.first;
      indicadores.addAll([
        if (r['estado'] != null) IndicadorInforme('Estado', '${r['estado']}'),
        if (total > 0) IndicadorInforme(_mayuscula(unidad), '$procesadas de $total'),
        if (r['responsable'] != null) IndicadorInforme('Responsable', '${r['responsable']}'),
        if (r['inicio'] != null) IndicadorInforme('Inicio', '${r['inicio']}'),
        if (r['fin'] != null) IndicadorInforme('Fin', '${r['fin']}'),
        if (r['duracion'] != null) IndicadorInforme('Duración', '${r['duracion']}'),
        if (r['tiempo_en_curso'] != null) IndicadorInforme('En curso', '${r['tiempo_en_curso']}'),
        IndicadorInforme('Novedades', '$lineasConNovedad'),
      ]);
      respuesta.addAll({
        'documento': r['documento'],
        if (r['estado'] != null) 'estado': r['estado'],
        if (r['origen'] != null) 'origen': r['origen'],
        if (r['tercero'] != null) 'tercero': r['tercero'],
        if (r['responsable'] != null) 'responsable': r['responsable'],
        if (r['inicio'] != null) 'inicio': r['inicio'],
        if (r['fin'] != null) 'fin': r['fin'],
        if (r['duracion'] != null) 'duracion': r['duracion'],
        if (r['tiempo_en_curso'] != null) 'tiempo_en_curso': r['tiempo_en_curso'],
        if (r['hora_actual_equipo'] != null) 'hora_actual_equipo': r['hora_actual_equipo'],
      });
    } else {
      final estados = <String, int>{};
      final responsables = <String, int>{};
      for (final r in resumenes) {
        estados['${r['estado'] ?? 'sin estado'}'] = (estados['${r['estado'] ?? 'sin estado'}'] ?? 0) + 1;
        final resp = '${r['responsable'] ?? 'Sin responsable'}';
        responsables[resp] = (responsables[resp] ?? 0) + 1;
      }
      final porAvance = [
        for (final r in resumenes)
          if (r['total'] != null && (r['total'] as int) > 0) r,
      ]..sort((a, b) => ((a['avance_porcentaje'] as num?) ?? 0).compareTo((b['avance_porcentaje'] as num?) ?? 0));
      indicadores.addAll([
        IndicadorInforme('Documentos', '${docs.length}'),
        if (total > 0) IndicadorInforme(_mayuscula(unidad), '$procesadas de $total'),
        if (promedio != null) IndicadorInforme('Duración promedio', duracion(promedio)),
        IndicadorInforme('Novedades', '$lineasConNovedad'),
      ]);
      if (porAvance.isNotEmpty) {
        secciones.add(SeccionInforme('Avance por documento (menor primero)', barras: [
          for (final r in porAvance.take(_maxBarras))
            BarraInforme(
              '${r['documento']}',
              ((r['procesadas'] as int?) ?? 0).toDouble(),
              (r['total'] as int).toDouble(),
              detalle: r['avance_porcentaje'] == null ? null : _pct(r['avance_porcentaje'] as num),
            ),
        ]));
      }
      secciones.add(SeccionInforme('Documentos por responsable', barras: _conteo(responsables)));
      secciones.add(SeccionInforme('Documentos por estado', barras: _conteo(estados)));
      respuesta.addAll({
        'por_estado': estados,
        'por_responsable': responsables,
        if (promedio != null) 'duracion_promedio': duracion(promedio),
        if (porAvance.isNotEmpty)
          'menor_avance': [
            for (final r in porAvance.take(3)) {'documento': r['documento'], 'avance_porcentaje': r['avance_porcentaje']},
          ],
      });
    }

    if (barrasCantidades.isNotEmpty) {
      secciones.add(SeccionInforme(
        'Cantidades hechas / pedidas',
        barras: barrasCantidades,
        lineas: [
          'Total: ${formatCantidad(hechaTotal)} de ${formatCantidad(pedidaTotal)}',
          if (faltantes.isNotEmpty) '${faltantes.length} productos con faltante',
        ],
      ));
    }
    if (novedades.isNotEmpty) {
      secciones.add(SeccionInforme('Novedades', barras: _conteo(novedades)));
    }

    final titulo = docs.length == 1 ? 'Informe ${resumenes.first['documento']}' : 'Informe ${tipo.nombre}';
    final subtitulo = docs.length == 1
        ? [tipo.nombre, resumenes.first['origen'], resumenes.first['tercero']].whereType<String>().join(' · ')
        : '${docs.length} documentos pendientes${filtro.isEmpty ? '' : ' · "$filtro"'}';
    return (
      respuesta: respuesta,
      informe: InformeOperacion(
        titulo: titulo,
        subtitulo: subtitulo,
        avance: avance,
        indicadores: indicadores,
        secciones: secciones,
      ),
    );
  }

  static String _mayuscula(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}
