import 'dart:async';

import 'package:sqflite/sqflite.dart';
import 'package:wms_app/core/services/productos_sync_service.dart';
import 'package:wms_app/features/inventario/data/datasources/inventario_local_data_source.dart';
import 'package:wms_app/injection_container.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_product/product_inventario_table.dart';

/// Resumen del catálogo de existencias (`product_quants`) para el asistente:
/// cuántos productos hay, por categoría, por unidad, etc.
///
/// Antes de contar pide la sincronización incremental del catálogo (la misma
/// que usa la app: solo trae lo cambiado) y luego cuenta en SQLite con
/// agregados, sin cargar el catálogo en memoria.
class ResumenProductosDataSource {
  final Future<Database> Function() _db;
  final Future<bool> Function() _sincronizar;
  final Future<String?> Function() _ultimaSync;

  ResumenProductosDataSource({
    Future<Database> Function()? db,
    Future<bool> Function()? sincronizar,
    Future<String?> Function()? ultimaSync,
  })  : _db = db ?? DataBaseSqlite().getDatabaseInstance,
        _sincronizar = sincronizar ?? _sincronizarCatalogo,
        _ultimaSync = ultimaSync ?? _marcaSync;

  static const _t = ProductInventarioTable.tableName;
  static const _maxCategorias = 10;

  /// true si el catálogo quedó al día.
  static Future<bool> _sincronizarCatalogo() async {
    try {
      final r = await ProductosSyncService.instance.download().timeout(const Duration(seconds: 60));
      return r is ProductosSyncSuccess;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> _marcaSync() async {
    try {
      return (await getIt<InventarioLocalDataSource>().marcaSyncCatalogo())?.since;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> resumir({String categoria = '', String ubicacion = ''}) async {
    final alDia = await _sincronizar();
    final db = await _db();

    final filtros = <String>[];
    final args = <Object>[];
    if (categoria.isNotEmpty) {
      filtros.add('category LIKE ?');
      args.add('%$categoria%');
    }
    if (ubicacion.isNotEmpty) {
      filtros.add('location_name LIKE ?');
      args.add('%$ubicacion%');
    }
    final where = filtros.isEmpty ? '' : 'WHERE ${filtros.join(' AND ')}';

    final tot = (await db.rawQuery('''
      SELECT COUNT(DISTINCT product_id) AS productos,
             COUNT(*) AS registros,
             COUNT(DISTINCT location_id) AS ubicaciones,
             COUNT(DISTINCT category) AS categorias,
             COUNT(DISTINCT CASE WHEN tracking = 'lot' THEN product_id END) AS con_lote
      FROM $_t $where
    ''', args)).first;

    final productos = (tot['productos'] as int?) ?? 0;
    if (productos == 0) {
      return {
        'total_productos': 0,
        if (categoria.isNotEmpty) 'filtro_categoria': categoria,
        if (ubicacion.isNotEmpty) 'filtro_ubicacion': ubicacion,
        if (!alDia) 'nota': 'No se pudo actualizar el catálogo; puede que no esté descargado en este equipo.',
      };
    }

    final cats = await db.rawQuery('''
      SELECT COALESCE(NULLIF(category, ''), 'Sin categoría') AS categoria,
             COUNT(DISTINCT product_id) AS productos
      FROM $_t $where
      GROUP BY 1 ORDER BY 2 DESC LIMIT $_maxCategorias
    ''', args);

    final unidades = await db.rawQuery('''
      SELECT COALESCE(NULLIF(uom, ''), 'sin unidad') AS unidad,
             COUNT(DISTINCT product_id) AS productos,
             ROUND(SUM(quantity), 2) AS cantidad
      FROM $_t $where
      GROUP BY 1 ORDER BY 2 DESC LIMIT 5
    ''', args);

    final categorias = (tot['categorias'] as int?) ?? 0;
    return {
      'total_productos': productos,
      'registros_de_stock': tot['registros'],
      'ubicaciones_con_stock': tot['ubicaciones'],
      'productos_con_lote': tot['con_lote'],
      'total_categorias': categorias,
      'por_categoria': [
        for (final c in cats) {'categoria': c['categoria'], 'productos': c['productos']},
      ],
      if (categorias > _maxCategorias) 'nota_categorias': 'Solo las $_maxCategorias categorías con más productos.',
      'por_unidad': [
        for (final u in unidades) {'unidad': u['unidad'], 'productos': u['productos'], 'cantidad': u['cantidad']},
      ],
      if (categoria.isNotEmpty) 'filtro_categoria': categoria,
      if (ubicacion.isNotEmpty) 'filtro_ubicacion': ubicacion,
      'alcance': 'Productos con existencias en los almacenes del usuario.',
      if (!alDia) 'nota': 'No se pudo actualizar el catálogo: los datos son de la última sincronización (${await _ultimaSync() ?? 'fecha desconocida'}).',
    };
  }
}
