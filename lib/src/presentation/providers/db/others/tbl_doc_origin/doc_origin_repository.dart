import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_doc_origin/doc_origin_table.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';

class DocOriginRepository {
  Future<void> insertAllDocsOrigins(
      List<Origin> listOfOrigins, String originType) async {
    final db = await DataBaseSqlite().getDatabaseInstance();

    try {
      await db.transaction((txn) async {
        final batch = txn.batch();

        for (var batchItem in listOfOrigins) {
          if (batchItem.id != null && batchItem.name != null) {
            final data = {
              DocOriginTable.columnId: batchItem.id,
              DocOriginTable.columnName: batchItem.name ?? '',
              DocOriginTable.columnIdBatch: batchItem.idBatch,
              DocOriginTable.columnOriginType: originType,
              DocOriginTable.columnSecuenciaWms: batchItem.secuenciaWms,
              DocOriginTable.columnPlacaWms: batchItem.placaWms,
              DocOriginTable.columnConsolidadoWms: batchItem.consolidadoWms,
            };

            // Elimina si existe (por ID), y luego inserta
            batch.delete(
              DocOriginTable.tableName,
              where:
                  '${DocOriginTable.columnId} = ? AND ${DocOriginTable.columnIdBatch} = ?',
              whereArgs: [batchItem.id, batchItem.idBatch],
            );

            batch.insert(
              DocOriginTable.tableName,
              data,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }

        // Ejecutar todas las operaciones en lote
        await batch.commit(noResult: true);
      });
    } catch (e) {
      // Si falla por columnas faltantes, reintentar sin los campos opcionales
      if (e.toString().contains('no column named')) {
        debugPrint("⚠️ Columnas faltantes en tbldoc_origin, reintentando sin campos opcionales");
        await db.transaction((txn) async {
          final batch = txn.batch();

          for (var batchItem in listOfOrigins) {
            if (batchItem.id != null && batchItem.name != null) {
              final data = {
                DocOriginTable.columnId: batchItem.id,
                DocOriginTable.columnName: batchItem.name ?? '',
                DocOriginTable.columnIdBatch: batchItem.idBatch,
                DocOriginTable.columnOriginType: originType,
                // Solo si son no-null, agregarlos
                if (batchItem.secuenciaWms != null)
                  DocOriginTable.columnSecuenciaWms: batchItem.secuenciaWms,
                if (batchItem.placaWms != null)
                  DocOriginTable.columnPlacaWms: batchItem.placaWms,
                if (batchItem.consolidadoWms != null)
                  DocOriginTable.columnConsolidadoWms: batchItem.consolidadoWms,
              };

              batch.delete(
                DocOriginTable.tableName,
                where:
                    '${DocOriginTable.columnId} = ? AND ${DocOriginTable.columnIdBatch} = ?',
                whereArgs: [batchItem.id, batchItem.idBatch],
              );

              batch.insert(
                DocOriginTable.tableName,
                data,
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }

          await batch.commit(noResult: true);
        });
      } else {
        rethrow;
      }
    }
  }

  Future<List<Origin>> getAllOriginsByIdBatch(
      int idBatch, String originType) async {
    try {
      final db = await DataBaseSqlite().getDatabaseInstance();

      // Consulta optimizada: incluir secuencia_wms, placa_wms y consolidado_wms
      final List<Map<String, dynamic>> maps = await db.query(
        DocOriginTable.tableName,
        columns: [
          DocOriginTable.columnId,
          DocOriginTable.columnName,
          DocOriginTable.columnIdBatch,
          DocOriginTable.columnOriginType,
          DocOriginTable.columnSecuenciaWms,
          DocOriginTable.columnPlacaWms,
          DocOriginTable.columnConsolidadoWms,
        ],
        where:
            '${DocOriginTable.columnIdBatch} = ? AND ${DocOriginTable.columnOriginType} = ?',
        whereArgs: [idBatch, originType],
      );

      // Mapeo directo
      return maps.map((map) => Origin.fromMap(map)).toList();
    } catch (e, s) {
      debugPrint("Error getAllOriginsByIdBatch: $e => $s");
      return [];
    }
  }
}
