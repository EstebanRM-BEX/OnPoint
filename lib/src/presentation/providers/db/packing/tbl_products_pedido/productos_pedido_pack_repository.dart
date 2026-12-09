// productos_pedidos_repository.dart

// ignore_for_file: unnecessary_string_interpolations, unrelated_type_equality_checks

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:wms_app/src/presentation/providers/db/database.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_products_pedido/productos_pedido_pack_table.dart';
import 'package:wms_app/src/presentation/views/wms_packing/models/lista_product_packing.dart';

class ProductosPedidosRepository {
  // Insertar producto duplicado
  Future<void> insertDuplicateProductoPedido(
    ProductoPedido producto,
    dynamic cantidad,
    String type,
  ) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();

      Map<String, dynamic> productCopy = {
        ProductosPedidosTable.columnProductId: producto.productId,
        ProductosPedidosTable.columnBatchId: producto.batchId,
        ProductosPedidosTable.columnPedidoId: producto.pedidoId,
        ProductosPedidosTable.columnIdMove: producto.idMove,
        ProductosPedidosTable.columnIdProduct: producto.idProduct,
        ProductosPedidosTable.columnBarcodeLocation:
            producto.barcodeLocation ?? '',
        ProductosPedidosTable.columnLoteId: producto.loteId ?? '',
        ProductosPedidosTable.columnLotId: producto.lotId ?? '',
        ProductosPedidosTable.columnLocationId: producto.locationId ?? '',
        ProductosPedidosTable.columnIdLocation: producto.idLocation ?? 0,
        ProductosPedidosTable.columnLocationDestId:
            producto.locationDestId ?? '',
        ProductosPedidosTable.columnIdLocationDest:
            producto.idLocationDest ?? 0,
        ProductosPedidosTable.columnQuantity: cantidad,
        ProductosPedidosTable.columnExpireDate: producto.expireDate ?? '',
        ProductosPedidosTable.columnTracking: producto.tracking ?? '',
        ProductosPedidosTable.columnBarcode: producto.barcode ?? '',
        ProductosPedidosTable.columnWeight: producto.weight ?? 0.0,
        ProductosPedidosTable.columnUnidades: producto.unidades ?? '',
        ProductosPedidosTable.columnIsLocationIsOk: 0,
        ProductosPedidosTable.columnIsQuantityIsOk: 0,
        ProductosPedidosTable.columnLocationDestIsOk: 0,
        ProductosPedidosTable.columnProductIsOk: 0,
        ProductosPedidosTable.columnObservation: 'Sin novedad',
        ProductosPedidosTable.columnIsSelected: 0,
        ProductosPedidosTable.columnIsProductSplit: 1,
        ProductosPedidosTable.columnType: type,
        ProductosPedidosTable.columnManejoTemperature:
            producto.manejaTemperatura ?? 0,
        ProductosPedidosTable.columnTemperature: producto.temperatura ?? 0.0,
        ProductosPedidosTable.columnImage: producto.image ?? '',
        ProductosPedidosTable.columnImageNovedad: producto.imageNovedad ?? '',
        ProductosPedidosTable.columnTimeSeparate: 0,
        ProductosPedidosTable.columnTimeSeparateStart: null,
        ProductosPedidosTable.columnTimeSeparateEnd: null,
        ProductosPedidosTable.columnProductCode: producto.productCode ?? '',
      };

      await db.insert(
        ProductosPedidosTable.tableName,
        productCopy,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      debugPrint("Producto duplicado insertado con éxito.");
    } catch (e, s) {
      debugPrint("Error al insertar producto duplicado: $e ==> $s");
    }
  }

  Future<void> insertProductosPedidos(
    List<ProductoPedido> productosList,
    String type,
  ) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();

      await db.transaction((txn) async {
        for (var producto in productosList) {
          final List<Map<String, dynamic>> existingProducto = await txn.query(
            ProductosPedidosTable.tableName,
            where:
                '${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnBatchId} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ?',
            whereArgs: [
              producto.idProduct,
              producto.batchId,
              producto.pedidoId,
              producto.idMove,
            ],
          );

          // Función para limpiar valores booleanos
          dynamic cleanValue(
            dynamic value, {
            String defaultString = '',
            num defaultNum = 0,
          }) {
            if (value is bool) return value ? defaultString : defaultString;
            return value ?? defaultString;
          }

          double cleanDouble(dynamic value) {
            if (value is bool || value == null) return 0.0;
            return double.tryParse(value.toString()) ?? 0.0;
          }

          // Campos que vienen de la API y son válidos tanto para INSERT como UPDATE
          Map<String, dynamic> dataMapBase = {
            ProductosPedidosTable.columnProductId:
                producto.productId is List && producto.productId.length > 1
                ? producto.productId[1]
                : '',
            ProductosPedidosTable.columnBatchId: producto.batchId,
            ProductosPedidosTable.columnPedidoId: producto.pedidoId,
            ProductosPedidosTable.columnIdMove: producto.idMove,
            ProductosPedidosTable.columnIdProduct: producto.idProduct,
            ProductosPedidosTable.columnBarcodeLocation: cleanValue(
              producto.barcodeLocation,
            ),
            ProductosPedidosTable.columnLoteId: producto.loteId,
            ProductosPedidosTable.columnLotId:
                producto.lotId is List && producto.lotId.isNotEmpty
                ? producto.lotId[1]
                : '',
            ProductosPedidosTable.columnLocationId:
                producto.locationId is List && producto.locationId.length > 1
                ? producto.locationId[1]
                : null,
            ProductosPedidosTable.columnIdLocation:
                producto.locationId is List && producto.locationId.length > 1
                ? producto.locationId[0]
                : null,
            ProductosPedidosTable.columnLocationDestId:
                producto.locationDestId is List &&
                    producto.locationDestId.length > 1
                ? producto.locationDestId[1]
                : null,
            ProductosPedidosTable.columnIdLocationDest:
                producto.locationDestId is List &&
                    producto.locationDestId.length > 1
                ? producto.locationDestId[0]
                : null,
            ProductosPedidosTable.columnQuantity: producto.quantity,
            ProductosPedidosTable.columnExpireDate: producto.expireDate,
            ProductosPedidosTable.columnTracking: cleanValue(
              producto.tracking,
            ).toString(),
            ProductosPedidosTable.columnBarcode: cleanValue(
              producto.barcode,
            ).toString(),
            ProductosPedidosTable.columnWeight: cleanDouble(producto.weight),
            ProductosPedidosTable.columnUnidades: cleanValue(
              producto.unidades,
            ).toString(),
            ProductosPedidosTable.columnType: type,
            ProductosPedidosTable.columnManejoTemperature:
                producto.manejaTemperatura ?? 0,
            ProductosPedidosTable.columnTemperature: cleanDouble(
              producto.temperatura,
            ),
            ProductosPedidosTable.columnImage: producto.image ?? '',
            ProductosPedidosTable.columnImageNovedad:
                producto.imageNovedad ?? '',
            ProductosPedidosTable.columnProductCode: producto.productCode ?? '',
          };

          if (existingProducto.isNotEmpty) {
            // En UPDATE no sobreescribimos time_separate: es calculado localmente
            // por _onSetPickingsEvent y no viene de la API.
            await txn.update(
              ProductosPedidosTable.tableName,
              dataMapBase,
              where:
                  '${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnBatchId} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ?',
              whereArgs: [
                producto.idProduct,
                producto.batchId,
                producto.pedidoId,
                producto.idMove,
              ],
            );
          } else {
            // En INSERT sí lo incluimos (valor inicial 0 para productos nuevos)
            await txn.insert(
              ProductosPedidosTable.tableName,
              {
                ...dataMapBase,
                ProductosPedidosTable.columnTimeSeparate:
                    producto.timeSeparate ?? 0,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      });
    } catch (e, s) {
      debugPrint("Error al insertar productos en productos_pedidos: $e ==> $s");
    }
  }

  Future<void> insertProductosOnPackage(
    List<ProductoPedido> productosList,
    String type,
  ) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();

      await db.transaction((txn) async {
        for (var producto in productosList) {
          final List<Map<String, dynamic>> existingProducto = await txn.query(
            ProductosPedidosTable.tableName,
            where:
                '${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnBatchId} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ?',
            whereArgs: [
              producto.idProduct,
              producto.batchId,
              producto.pedidoId,
              producto.idMove,
            ],
          );

          if (existingProducto.isNotEmpty) {
            await txn.update(
              ProductosPedidosTable.tableName,
              {
                ProductosPedidosTable.columnProductId:
                    producto.productId[1] ?? '',
                ProductosPedidosTable.columnBatchId: producto.batchId,
                ProductosPedidosTable.columnPedidoId: producto.pedidoId,
                ProductosPedidosTable.columnIdMove: producto.idMove,
                ProductosPedidosTable.columnIdProduct: producto.idProduct,
                ProductosPedidosTable.columnLotId:
                    (producto.loteId != null && producto.loteId!.isNotEmpty)
                    ? producto.loteId![1]
                    : "",
                ProductosPedidosTable.columnQuantity: producto.quantity,
                ProductosPedidosTable.columnWeight: producto.weight == false
                    ? 0
                    : producto.weight.toDouble(),
                ProductosPedidosTable.columnUnidades: producto.unidades == false
                    ? ""
                    : producto.unidades.toString(),
                ProductosPedidosTable.columnIsCertificate:
                    producto.isCertificate,
                ProductosPedidosTable.columnIsPackage: 1,
                ProductosPedidosTable.columnIdPackage: producto.idPackage,
                ProductosPedidosTable.columnPackageName: producto.packageName,
                ProductosPedidosTable.columnObservation: producto.observation,
                ProductosPedidosTable.columnQuantitySeparate:
                    producto.quantitySeparate,
                ProductosPedidosTable.columnIsSeparate: 1,
                ProductosPedidosTable.columnTracking: producto.tracking == false
                    ? ""
                    : producto.tracking.toString(),
                ProductosPedidosTable.columnType: type,
                ProductosPedidosTable.columnImage: producto.image ?? '',
                ProductosPedidosTable.columnImageNovedad:
                    producto.imageNovedad ?? '',
                ProductosPedidosTable.columnManejoTemperature:
                    producto.manejaTemperatura ?? 0,
                ProductosPedidosTable.columnTemperature:
                    producto.temperatura ?? 0.0,
                ProductosPedidosTable.columnLocationId:
                    producto.locationId is List &&
                        producto.locationId.length > 1
                    ? producto.locationId[1]
                    : null,
                ProductosPedidosTable.columnIdLocation:
                    producto.locationId is List &&
                        producto.locationId.length > 1
                    ? producto.locationId[0]
                    : null,
                ProductosPedidosTable.columnLocationDestId:
                    producto.locationDestId is List &&
                        producto.locationDestId.length > 1
                    ? producto.locationDestId[1]
                    : null,
                ProductosPedidosTable.columnIdLocationDest:
                    producto.locationDestId is List &&
                        producto.locationDestId.length > 1
                    ? producto.locationDestId[0]
                    : null,
                ProductosPedidosTable.columnTimeSeparate:
                    producto.timeSeparate ?? 0,
                ProductosPedidosTable.columnProductCode:
                    producto.productCode ?? '',
              },
              where:
                  '${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnBatchId} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ?',
              whereArgs: [
                producto.idProduct,
                producto.batchId,
                producto.pedidoId,
                producto.idMove,
              ],
            );
          } else {
            await txn.insert(
              ProductosPedidosTable.tableName,
              {
                ProductosPedidosTable.columnProductId:
                    producto.productId[1] ?? '',
                ProductosPedidosTable.columnBatchId: producto.batchId,
                ProductosPedidosTable.columnPedidoId: producto.pedidoId,
                ProductosPedidosTable.columnIdMove: producto.idMove,
                ProductosPedidosTable.columnIdProduct: producto.idProduct,
                ProductosPedidosTable.columnLotId:
                    (producto.loteId != null && producto.loteId!.isNotEmpty)
                    ? producto.loteId![1]
                    : "",
                ProductosPedidosTable.columnQuantity: producto.quantity,
                ProductosPedidosTable.columnWeight: producto.weight == false
                    ? 0
                    : producto.weight.toDouble(),
                ProductosPedidosTable.columnUnidades: producto.unidades == false
                    ? ""
                    : producto.unidades.toString(),
                ProductosPedidosTable.columnIsCertificate:
                    producto.isCertificate,
                ProductosPedidosTable.columnIsPackage: 1,
                ProductosPedidosTable.columnIdPackage: producto.idPackage,
                ProductosPedidosTable.columnPackageName: producto.packageName,
                ProductosPedidosTable.columnObservation: producto.observation,
                ProductosPedidosTable.columnQuantitySeparate:
                    producto.quantitySeparate,
                ProductosPedidosTable.columnIsSeparate: 1,
                ProductosPedidosTable.columnTracking: producto.tracking == false
                    ? ""
                    : producto.tracking.toString(),
                ProductosPedidosTable.columnType: type,
                ProductosPedidosTable.columnImage: producto.image ?? '',
                ProductosPedidosTable.columnImageNovedad:
                    producto.imageNovedad ?? '',
                ProductosPedidosTable.columnManejoTemperature:
                    producto.manejaTemperatura ?? 0,
                ProductosPedidosTable.columnTemperature:
                    producto.temperatura ?? 0.0,
                ProductosPedidosTable.columnLocationId:
                    producto.locationId is List &&
                        producto.locationId.length > 1
                    ? producto.locationId[1]
                    : null,
                ProductosPedidosTable.columnIdLocation:
                    producto.locationId is List &&
                        producto.locationId.length > 1
                    ? producto.locationId[0]
                    : null,
                ProductosPedidosTable.columnLocationDestId:
                    producto.locationDestId is List &&
                        producto.locationDestId.length > 1
                    ? producto.locationDestId[1]
                    : null,
                ProductosPedidosTable.columnIdLocationDest:
                    producto.locationDestId is List &&
                        producto.locationDestId.length > 1
                    ? producto.locationDestId[0]
                    : null,
                ProductosPedidosTable.columnTimeSeparate:
                    producto.timeSeparate ?? 0,
                ProductosPedidosTable.columnProductCode:
                    producto.productCode ?? '',
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      });
    } catch (e, s) {
      debugPrint(
        "Error al insertar productos de paquetes ya creado : $e ==> $s",
      );
    }
  }

  // Obtener productos de un pedido
  Future<List<ProductoPedido>> getProductosPedido(
    int pedidoId,
    String type,
  ) async {
    debugPrint('idPedido: $pedidoId');
    Database db = await DataBaseSqlite().getDatabaseInstance();
    final List<Map<String, dynamic>> maps = await db.query(
      ProductosPedidosTable.tableName,
      where:
          '${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnType} = ?',
      whereArgs: [pedidoId, type],
    );
    return maps.map((map) => ProductoPedido.fromMap(map)).toList();
  }

  Future<ProductoPedido> getProductoPedidoById(
    int pedidoId,
    int idMove,
    String type,
  ) async {
    debugPrint('idPedido: $pedidoId   idMove: $idMove');
    final db = await DataBaseSqlite().getDatabaseInstance();

    final List<Map<String, dynamic>> maps = await db.query(
      ProductosPedidosTable.tableName,
      where:
          '${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ? AND ${ProductosPedidosTable.columnType} = ?',
      whereArgs: [pedidoId, idMove, type],
    );

    if (maps.isNotEmpty) {
      return ProductoPedido.fromMap(maps.first);
    } else {
      throw Exception(
        'ProductoPedido no encontrado con pedidoId: $pedidoId y idMove: $idMove',
      );
    }
  }

  // Obtiene el producto pendiente (is_certificate IS NULL) para calcular correctamente
  // el tiempo de separación cuando existen duplicados con el mismo idMove.
  Future<ProductoPedido> getProductoPedidoPendingById(
    int pedidoId,
    int idMove,
    String type,
  ) async {
    debugPrint(
      '🔍 getProductoPedidoPendingById: pedidoId=$pedidoId  idMove=$idMove',
    );
    final db = await DataBaseSqlite().getDatabaseInstance();

    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT * FROM ${ProductosPedidosTable.tableName} '
      'WHERE ${ProductosPedidosTable.columnPedidoId} = ? '
      'AND ${ProductosPedidosTable.columnIdMove} = ? '
      'AND ${ProductosPedidosTable.columnType} = ? '
      'AND ${ProductosPedidosTable.columnIsCertificate} IS NULL',
      [pedidoId, idMove, type],
    );

    if (maps.isNotEmpty) {
      return ProductoPedido.fromMap(maps.first);
    } else {
      // Fallback: retornar cualquier row con ese idMove
      return getProductoPedidoById(pedidoId, idMove, type);
    }
  }

  Future<List<ProductoPedido>> getAllProductosPedidos() async {
    try {
      final Database db = await DataBaseSqlite().getDatabaseInstance();

      // Realiza una consulta a la tabla sin ninguna cláusula WHERE
      final List<Map<String, dynamic>> maps = await db.query(
        ProductosPedidosTable.tableName,
        // Opcional: puedes añadir un 'orderBy' si quieres una ordenación por defecto
        // Por ejemplo, por ID o nombre de producto
        // orderBy: '${ProductosPedidosTable.columnProductId} ASC',
      );

      // Mapea cada Map de la base de datos a un objeto ProductoPedido.
      // La robustez del mapeo recae en la implementación de ProductoPedido.fromMap.
      return maps.map((map) => ProductoPedido.fromMap(map)).toList();
    } catch (e, s) {
      debugPrint(
        "Error al obtener todos los productos de tbl_products_pedido: $e\n$s",
      );
      // Retorna una lista vacía en caso de error para que la aplicación pueda continuar.
      return [];
    }
  }

  // Actualizar el campo de la tabla productos_pedidos (unpacking)
  // `rowId` (PK) apunta a una fila exacta: cuando un producto se dividió
  // varias veces y quedaron filas gemelas con el mismo idProduct/idMove/
  // idPackage en un mismo paquete, el filtro compuesto desempacaba todas a la
  // vez. Con `rowId` se revierte únicamente la fila seleccionada por el usuario.
  Future<int?> setFieldTableProductosPedidosUnPacking(
    int pedidoId,
    int productId,
    String field,
    dynamic setValue,
    int idMove,
    int idPackage,
    String type, {
    int? rowId,
  }) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();
    final int? resUpdate;
    if (rowId != null) {
      resUpdate = await db.rawUpdate(
        'UPDATE ${ProductosPedidosTable.tableName} SET $field = ? WHERE ${ProductosPedidosTable.columnId} = ?',
        [setValue, rowId],
      );
    } else {
      resUpdate = await db.rawUpdate(
        'UPDATE ${ProductosPedidosTable.tableName} SET $field = ? WHERE ${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ? AND ${ProductosPedidosTable.columnIdPackage} = ? AND ${ProductosPedidosTable.columnType} = ?',
        [setValue, productId, pedidoId, idMove, idPackage, type],
      );
    }
    debugPrint("update unpacking tblproductos_pedidos: $resUpdate");
    return resUpdate;
  }

  // Actualizar la tabla de productos de un pedido (separados)
  Future<int?> setFieldTableProductosPedidos3(
    int pedidoId,
    int productId,
    String field,
    dynamic setValue,
    int idMove,
    String type,
  ) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();
    final resUpdate = await db.rawUpdate(
      'UPDATE ${ProductosPedidosTable.tableName} SET $field = ? WHERE ${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ? AND ${ProductosPedidosTable.columnIsCertificate} IS NULL AND ${ProductosPedidosTable.columnType} = ?',
      [setValue, productId, pedidoId, idMove, type],
    );
    debugPrint(
      "☢️3 update separated tblproductos_pedidos: ($field): $resUpdate",
    );
    return resUpdate;
  }

  Future<String> getFieldTableProductsPedidos(
    int pedidoId,
    int productId,
    String field,
    int idMove,
    String type,
  ) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final res = await db.rawQuery(
        '''
      SELECT $field FROM  ${ProductosPedidosTable.tableName}  WHERE ${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ? AND ${ProductosPedidosTable.columnIsCertificate} IS NULL AND ${ProductosPedidosTable.columnType} = ?
    ''',
        [productId, pedidoId, idMove, type],
      );
      if (res.isNotEmpty) {
        String responsefield = res[0]['$field'].toString();
        return responsefield;
      }
      return "";
    } catch (e, s) {
      debugPrint("error getFieldTableProductsPick: $e => $s");
    }
    return "";
  }

  // Actualizar la tabla de productos de un pedido (con certificado y sin paquete)
  Future<int?> setFieldTableProductosPedidos2(
    int pedidoId,
    int productId,
    String field,
    dynamic setValue,
    int idMove,
    String type,
  ) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();
    final resUpdate = await db.rawUpdate(
      'UPDATE ${ProductosPedidosTable.tableName} SET $field = ? WHERE ${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ? AND ${ProductosPedidosTable.columnIsCertificate} = 1 AND ${ProductosPedidosTable.columnIsPackage} = 0 AND ${ProductosPedidosTable.columnType} = ?',
      [setValue, productId, pedidoId, idMove, type],
    );
    debugPrint(
      "☢️2 update tblproductos_pedidos (certificate and no package): ($field): $resUpdate",
    );
    return resUpdate;
  }

  // Revertir varios campos de un producto en productos_pedidos a sus valores predeterminados.
  // Si se conoce el `id` (PK) de la fila se filtra únicamente por él: cuando un
  // producto se divide varias veces existen varias filas certificadas con el
  // mismo idProduct/pedidoId/idMove/type, y el filtro compuesto revertía todas
  // a la vez en lugar de solo la fila seleccionada por el usuario.
  Future<int?> revertProductFields(
    int pedidoId,
    int productId,
    int idMove,
    String type, {
    int? id,
  }) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();

    // El mapa de valores que se van a actualizar
    final Map<String, dynamic> updatedValues = {
      "is_separate": null,
      "is_selected": null,
      "is_location_is_ok": 0,
      "product_is_ok": 0,
      "location_dest_is_ok": 0,
      "is_quantity_is_ok": 0,
      "time_separate": 0.0,
      "time_separate_start": null,
      "time_separate_end": null,
      "quantity_separate": null,
      "observation": null,
      "image_novedad": "",
      "image": "",
      "temperatura": 0,
      "is_certificate": null,
      "is_package": null,
    };

    final String where;
    final List<Object?> whereArgs;
    if (id != null) {
      where = '${ProductosPedidosTable.columnId} = ?';
      whereArgs = [id];
    } else {
      where =
          '${ProductosPedidosTable.columnIdProduct} = ? AND '
          '${ProductosPedidosTable.columnPedidoId} = ? AND '
          '${ProductosPedidosTable.columnIdMove} = ? AND '
          '${ProductosPedidosTable.columnType} = ?';
      whereArgs = [productId, pedidoId, idMove, type];
    }

    final resUpdate = await db.update(
      ProductosPedidosTable.tableName,
      updatedValues,
      where: where,
      whereArgs: whereArgs,
    );

    debugPrint("✅ Producto revertido en la BD. Filas afectadas: $resUpdate");
    return resUpdate;
  }

  Future<int?> revertProductFieldsSplit(
    int pedidoId,
    int productId,
    int idMove,
    String type,
  ) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();

    // El mapa de valores que se van a actualizar
    final Map<String, dynamic> updatedValues = {
      "is_separate": null,
      "is_selected": null,
      "is_location_is_ok": 0,
      "product_is_ok": 0,
      "location_dest_is_ok": 0,
      "is_quantity_is_ok": 0,
      "time_separate": 0.0,
      "time_separate_start": null,
      "time_separate_end": null,
      "quantity_separate": null,
      "observation": null,
      "image_novedad": "",
      "image": "",
      "temperatura": 0,
      "is_certificate": null,
      "is_package": null,
    };

    final resUpdate = await db.update(
      ProductosPedidosTable.tableName,
      updatedValues,
      where:
          '${ProductosPedidosTable.columnIdProduct} = ? AND '
          '${ProductosPedidosTable.columnPedidoId} = ? AND '
          '${ProductosPedidosTable.columnIdMove} = ?'
          ' AND ${ProductosPedidosTable.columnType} = ?',
      whereArgs: [productId, pedidoId, idMove, type],
    );

    debugPrint("✅ Producto revertido en la BD. Filas afectadas: $resUpdate");
    return resUpdate;
  }

  // `certifiedRowId` identifica la fila certificada exacta que se está
  // deshaciendo (su PK). Sin él, cuando un producto se dividió más de una
  // vez y hay varias filas certificadas con el mismo idProduct/idMove, el
  // DELETE borraba todas en lugar de solo la seleccionada por el usuario.
  Future<int?> findAndAddQuantityAndDelete(
    int productId,
    int idMoveToUpdate,
    dynamic quantityToAdd,
    int idPedido,
    String type, {
    int? certifiedRowId,
  }) async {
    // Renombrado idMove a idMoveToUpdate para claridad
    Database db = await DataBaseSqlite().getDatabaseInstance();
    int? rowsAffected;

    // Asegurar que quantityToAdd es double
    final double safeQuantityToAdd = (quantityToAdd as num).toDouble();

    await db.transaction((txn) async {
      // 1️⃣ Buscar y obtener la cantidad del producto para actualizar (Búsqueda por idMoveToUpdate)
      final List<Map<String, dynamic>> productsToUpdate = await txn.query(
        ProductosPedidosTable.tableName,
        columns: [
          ProductosPedidosTable.columnId,
          ProductosPedidosTable.columnQuantity,
        ],
        where:
            '${ProductosPedidosTable.columnIdProduct} = ? AND '
            '${ProductosPedidosTable.columnIdMove} = ? AND '
            '${ProductosPedidosTable.columnPedidoId} = ? AND '
            '${ProductosPedidosTable.columnIsSeparate} IS NULL AND '
            '${ProductosPedidosTable.columnIsProductSplit} = 1 AND '
            '${ProductosPedidosTable.columnIsSelected} = 0 AND '
            '${ProductosPedidosTable.columnIsPackage} IS NULL AND '
            '${ProductosPedidosTable.columnType} = ?',
        whereArgs: [productId, idMoveToUpdate, idPedido, type],
        limit: 1,
      );

      if (productsToUpdate.isNotEmpty) {
        final pendingRowId =
            productsToUpdate.first[ProductosPedidosTable.columnId] as int;
        final currentQuantity =
            (productsToUpdate.first[ProductosPedidosTable.columnQuantity]
                    as num)
                .toDouble();
        final newQuantity = currentQuantity + safeQuantityToAdd;

        // 2️⃣ Actualizar la cantidad de la fila pendiente encontrada (por su id exacto)
        rowsAffected = await txn.update(
          ProductosPedidosTable.tableName,
          {ProductosPedidosTable.columnQuantity: newQuantity},
          where: '${ProductosPedidosTable.columnId} = ?',
          whereArgs: [pendingRowId],
        );

        // 3️⃣ Eliminar únicamente la fila certificada seleccionada por el usuario
        final int rowsDeleted;
        if (certifiedRowId != null) {
          rowsDeleted = await txn.delete(
            ProductosPedidosTable.tableName,
            where: '${ProductosPedidosTable.columnId} = ?',
            whereArgs: [certifiedRowId],
          );
        } else {
          rowsDeleted = await txn.delete(
            ProductosPedidosTable.tableName,
            where:
                '${ProductosPedidosTable.columnIdProduct} = ? AND '
                '${ProductosPedidosTable.columnIdMove} = ? AND '
                '${ProductosPedidosTable.columnPedidoId} = ? AND '
                '${ProductosPedidosTable.columnIsSeparate} = 1 AND '
                '${ProductosPedidosTable.columnIsSelected} = 1 AND '
                '${ProductosPedidosTable.columnIsPackage} = 0 AND '
                '${ProductosPedidosTable.columnIsCertificate} = 1 AND '
                '${ProductosPedidosTable.columnIsProductSplit} = 1 AND '
                '${ProductosPedidosTable.columnType} = ?',
            whereArgs: [productId, idMoveToUpdate, idPedido, type],
          );
        }

        debugPrint(
          "✅ Producto actualizado exitosamente. Filas afectadas: $rowsAffected",
        );
        debugPrint(
          "✅ Producto eliminado exitosamente. Filas eliminadas: $rowsDeleted",
        );
      } else {
        // No encontrar el remanente pendiente NO es "nada que hacer" — es un
        // estado inconsistente: el bloc solo llega hasta acá porque ya
        // confirmó que existe un producto en curso con el mismo idMove
        // (listOfProductosProgress). Si esta búsqueda más estricta no lo
        // encuentra (ej. el operario ya lo seleccionó/empezó a separar y
        // cambiaron esos campos), antes se quedaba en silencio sin borrar
        // ni avisar nada — "Aceptar" no hacía absolutamente nada.
        debugPrint(
          "⚠️ No se encontró el remanente pendiente para deshacer la división.",
        );
        throw Exception(
          'No se pudo deshacer: el producto pendiente de esta división ya fue modificado. Actualiza la lista e intenta de nuevo.',
        );
      }
    });

    return rowsAffected;
  }

  // Actualizar la tabla de productos de un pedido (con certificado y paquete)
  Future<int?> setFieldTableProductosPedidos2String(
    int pedidoId,
    int productId,
    String field,
    dynamic setValue,
    int idMove,
    String type,
  ) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();
    final resUpdate = await db.rawUpdate(
      "UPDATE ${ProductosPedidosTable.tableName} SET $field = ? WHERE ${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ? AND ${ProductosPedidosTable.columnIsCertificate} = 1 AND ${ProductosPedidosTable.columnIsPackage} = 0 AND ${ProductosPedidosTable.columnType} = ?",
      [setValue?.toString(), productId, pedidoId, idMove, type],
    );
    debugPrint(
      "☢️2String update tblproductos_pedidos (certificate and no package) String: ($field): $resUpdate",
    );
    return resUpdate;
  }

  // Actualizar la tabla de productos de un pedido (separados, sin certificado)
  Future<int?> setFieldTableProductosPedidos3String(
    int pedidoId,
    int productId,
    String field,
    dynamic setValue,
    int idMove,
    String type,
  ) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();
    final resUpdate = await db.rawUpdate(
      "UPDATE ${ProductosPedidosTable.tableName} SET $field = ? WHERE ${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ? AND ${ProductosPedidosTable.columnIsCertificate} = 0 AND ${ProductosPedidosTable.columnIsPackage} = 1 AND ${ProductosPedidosTable.columnType} = ?",
      [setValue?.toString(), productId, pedidoId, idMove, type],
    );
    debugPrint(
      "☢️3String update separated tblproductos_pedidos ($field): $resUpdate",
    );
    return resUpdate;
  }

  //*metodo para actualizar la tabla de productos de un pedido

  // Método: Actualizar un campo específico en la tabla productos_pedidos
  Future<int?> setFieldTableProductosPedidos(
    int pedidoId,
    int productId,
    String field,
    dynamic setValue,
    int idMove,
    String type,
  ) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();
    final resUpdate = await db.rawUpdate(
      'UPDATE ${ProductosPedidosTable.tableName} SET $field = ? WHERE ${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnIdMove} = ? AND ${ProductosPedidosTable.columnType} = ?',
      [setValue, productId, pedidoId, idMove, type],
    );

    debugPrint(
      "☢️ update tblproductos_pedidos type: $type (idProduct ----($productId)) -------($field): $resUpdate",
    );

    return resUpdate;
  }

  // Incrementar cantidad de producto separado para empaque
  // Solo afecta el row pendiente (is_certificate IS NULL) para no pisar el original certificado.
  Future<int?> incremenQtytProductSeparatePacking(
    int pedidoId,
    int productId,
    int idMove,
    dynamic quantity,
    String type,
  ) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();
    return await db.transaction((txn) async {
      final result = await txn.rawQuery(
        'SELECT ${ProductosPedidosTable.columnQuantitySeparate} '
        'FROM ${ProductosPedidosTable.tableName} '
        'WHERE ${ProductosPedidosTable.columnPedidoId} = ? '
        'AND ${ProductosPedidosTable.columnIdProduct} = ? '
        'AND ${ProductosPedidosTable.columnIdMove} = ? '
        'AND ${ProductosPedidosTable.columnType} = ? '
        'AND ${ProductosPedidosTable.columnIsCertificate} IS NULL',
        [pedidoId, productId, idMove, type],
      );

      if (result.isNotEmpty) {
        dynamic currentQty =
            (result.first[ProductosPedidosTable.columnQuantitySeparate]);

        dynamic newQty = currentQty + quantity;
        return await txn.rawUpdate(
          'UPDATE ${ProductosPedidosTable.tableName} '
          'SET ${ProductosPedidosTable.columnQuantitySeparate} = ? '
          'WHERE ${ProductosPedidosTable.columnPedidoId} = ? '
          'AND ${ProductosPedidosTable.columnIdProduct} = ? '
          'AND ${ProductosPedidosTable.columnIdMove} = ? '
          'AND ${ProductosPedidosTable.columnType} = ? '
          'AND ${ProductosPedidosTable.columnIsCertificate} IS NULL',
          [newQty, pedidoId, productId, idMove, type],
        );
      }
      return null; // No encontrado
    });
  }

  // Método: Actualizar la novedad (observación) en la tabla productos_pedidos
  Future<int?> updateNovedadPacking(
    int pedidoId,
    int productId,
    String novedad,
    String type,
  ) async {
    Database db = await DataBaseSqlite().getDatabaseInstance();
    final resUpdate = await db.rawUpdate(
      "UPDATE ${ProductosPedidosTable.tableName} SET ${ProductosPedidosTable.columnObservation} = ? WHERE ${ProductosPedidosTable.columnIdProduct} = ? AND ${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnType} = ?",
      [novedad, productId, pedidoId, type],
    );

    debugPrint("updateNovedad: $resUpdate");
    return resUpdate;
  }

  Future<int> updateProductosBatch({
    required List<ProductoPedido> productos,
    required Map<String, dynamic> fieldsToUpdate,
    required bool isCertificate,
  }) async {
    if (productos.isEmpty) return 0;

    final db = await DataBaseSqlite().getDatabaseInstance();
    int totalUpdated = 0;

    // Usamos una transacción para asegurar atomicidad
    await db.transaction((txn) async {
      // Preparamos la consulta base
      final setClauses = fieldsToUpdate.keys
          .map((key) => "$key = ?")
          .join(', ');
      final setValues = fieldsToUpdate.values.toList();
      final condition = isCertificate
          ? "AND is_certificate = 1 AND is_package = 0"
          : "AND is_certificate IS NULL";

      // Actualizamos cada producto individualmente pero en una sola transacción
      for (final producto in productos) {
        if (producto.idProduct == null ||
            producto.pedidoId == null ||
            producto.idMove == null) {
          continue;
        }

        final sql =
            '''
        UPDATE ${ProductosPedidosTable.tableName}
        SET $setClauses
        WHERE ${ProductosPedidosTable.columnIdProduct} = ?
        AND ${ProductosPedidosTable.columnPedidoId} = ?
        AND ${ProductosPedidosTable.columnIdMove} = ? 
        $condition
      ''';

        final result = await txn.rawUpdate(sql, [
          ...setValues,
          producto.idProduct,
          producto.pedidoId,
          producto.idMove,
        ]);

        totalUpdated += result;
      }
    });

    return totalUpdated;
  }

  //metodo para eliminar todos los productos de un  typo de pedido
  Future<int> deleteAllProductosByType(String type) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final int result = await db.delete(
        ProductosPedidosTable.tableName,
        where: '${ProductosPedidosTable.columnType} = ?',
        whereArgs: [type],
      );
      debugPrint("Productos eliminados del tipo $type: $result");
      return result;
    } catch (e, s) {
      debugPrint("Error al eliminar productos del tipo $type: $e ==> $s");
      return 0;
    }
  }

  // Elimina todos los productos de un pedido específico
  Future<int> deleteProductosByPedidoId(int pedidoId, String type) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final int result = await db.delete(
        ProductosPedidosTable.tableName,
        where:
            '${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnType} = ?',
        whereArgs: [pedidoId, type],
      );
      debugPrint('🗑️ Productos eliminados del pedido $pedidoId: $result');
      return result;
    } catch (e, s) {
      debugPrint('Error deleteProductosByPedidoId: $e ==> $s');
      return 0;
    }
  }

  // Elimina los productos empacados (is_package=1) de un pedido cuyo paquete
  // ya no viene en la API. Los separados sin empacar no se tocan.
  Future<int> deletePackedProductsNotInPackages(
    int pedidoId,
    List<int> keepPackageIds,
    String type,
  ) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final notIn = keepPackageIds.isEmpty
          ? ''
          : ' AND (${ProductosPedidosTable.columnIdPackage} IS NULL OR ${ProductosPedidosTable.columnIdPackage} NOT IN (${List.filled(keepPackageIds.length, '?').join(',')}))';
      final int result = await db.delete(
        ProductosPedidosTable.tableName,
        where:
            '${ProductosPedidosTable.columnPedidoId} = ? AND ${ProductosPedidosTable.columnType} = ? AND ${ProductosPedidosTable.columnIsPackage} = 1$notIn',
        whereArgs: [pedidoId, type, ...keepPackageIds],
      );
      if (result > 0) {
        debugPrint('🗑️ Productos empacados obsoletos eliminados del pedido $pedidoId: $result');
      }
      return result;
    } catch (e, s) {
      debugPrint('Error deletePackedProductsNotInPackages: $e ==> $s');
      return 0;
    }
  }

  /// Filas locales de un pedido agrupadas por `id_move`, para comparar contra
  /// lo que manda la API en el refresco.
  Future<Map<int, int>> countRowsByMove(int pedidoId, String type) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final rows = await db.rawQuery(
        'SELECT ${ProductosPedidosTable.columnIdMove} as move, COUNT(*) as total '
        'FROM ${ProductosPedidosTable.tableName} '
        'WHERE ${ProductosPedidosTable.columnPedidoId} = ? '
        'AND ${ProductosPedidosTable.columnType} = ? '
        'GROUP BY ${ProductosPedidosTable.columnIdMove}',
        [pedidoId, type],
      );
      return {
        for (final r in rows)
          if (r['move'] != null) (r['move'] as num).toInt(): (r['total'] as num).toInt(),
      };
    } catch (e, s) {
      debugPrint('Error countRowsByMove: $e ==> $s');
      return {};
    }
  }

  /// Borra las filas de un pedido cuyo `id_move` ya no viene en la API
  /// (movimientos cancelados o reemplazados en Odoo). Sin esto la sincronización
  /// solo hace upsert y el pedido muestra más líneas de las que existen.
  Future<int> deleteProductsNotInMoves(
    int pedidoId,
    List<int> keepMoves,
    String type,
  ) async {
    if (keepMoves.isEmpty) return 0; // sin referencia: no borramos nada
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final placeholders = List.filled(keepMoves.length, '?').join(',');
      final int result = await db.delete(
        ProductosPedidosTable.tableName,
        where:
            '${ProductosPedidosTable.columnPedidoId} = ? AND '
            '${ProductosPedidosTable.columnType} = ? AND '
            '(${ProductosPedidosTable.columnIdMove} IS NULL OR '
            '${ProductosPedidosTable.columnIdMove} NOT IN ($placeholders))',
        whereArgs: [pedidoId, type, ...keepMoves],
      );
      if (result > 0) {
        debugPrint('🗑️ Líneas huérfanas del pedido $pedidoId: $result');
      }
      return result;
    } catch (e, s) {
      debugPrint('Error deleteProductsNotInMoves: $e ==> $s');
      return 0;
    }
  }

  /// Borra las filas empacadas que quedaron apuntando a un paquete que ya no
  /// existe. Se usa al eliminar el paquete tras desempacar: si no, quedan
  /// huérfanas y tab5 las sigue listando bajo un paquete inexistente.
  Future<int> deleteProductsByPackageId(int idPackage, String type) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final int result = await db.delete(
        ProductosPedidosTable.tableName,
        where:
            '${ProductosPedidosTable.columnIdPackage} = ? AND '
            '${ProductosPedidosTable.columnType} = ?',
        whereArgs: [idPackage, type],
      );
      if (result > 0) {
        debugPrint('🗑️ Productos huérfanos del paquete $idPackage: $result');
      }
      return result;
    } catch (e, s) {
      debugPrint('Error deleteProductsByPackageId: $e ==> $s');
      return 0;
    }
  }

  /// Inserta en el paquete las filas que devuelve la respuesta de empaque y
  /// borra las locales que se enviaron (`localRowIds`).
  ///
  /// Al dividir, Odoo crea un movimiento nuevo para la parte empacada: la fila
  /// del paquete queda con el `id_move` de la respuesta y la copia que quedó en
  /// "por hacer" conserva el original, por eso no se toca acá.
  Future<void> replacePackedRowsFromApi({
    required List<int> localRowIds,
    required List<Map<String, Object?>> packedRows,
    required String type,
  }) async {
    if (packedRows.isEmpty) return;
    const t = ProductosPedidosTable.tableName;
    Database db = await DataBaseSqlite().getDatabaseInstance();

    await db.transaction((txn) async {
      if (localRowIds.isNotEmpty) {
        final placeholders = List.filled(localRowIds.length, '?').join(',');
        final deleted = await txn.delete(
          t,
          where: '${ProductosPedidosTable.columnId} IN ($placeholders)',
          whereArgs: localRowIds,
        );
        debugPrint('📦 filas locales reemplazadas al empacar: $deleted');
      }

      for (final row in packedRows) {
        await txn.insert(
          t,
          {...row, ProductosPedidosTable.columnType: type},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      debugPrint('📦 filas insertadas en el paquete: ${packedRows.length}');
    });
  }

  /// Sincroniza SQLite con la respuesta de desempaque de UNA línea.
  ///
  /// Borra la fila empacada (`packedRowId`) y deja la cantidad en "por hacer".
  /// La coincidencia NO se busca por `id_move` —Odoo crea uno nuevo en cada
  /// división, así que nunca coincide— sino por producto + lote + ubicación de
  /// origen. Si hay fila compatible se le recalcula la cantidad; si no, se
  /// inserta la que manda la respuesta.
  ///
  /// `apiQuantity` es el total del move que queda por hacer según el backend;
  /// lo que el operario ya tenga separado sin empacar en el dispositivo se
  /// descuenta (20 con 7 en proceso deja 13 en "por hacer").
  Future<void> restoreUnpackedProduct({
    required int pedidoId,
    required int packedRowId,
    required int? idProduct,
    required dynamic loteId,
    required String? barcodeLocation,
    required double apiQuantity,
    required Map<String, Object?> apiRow,
    required String type,
  }) async {
    const t = ProductosPedidosTable.tableName;
    Database db = await DataBaseSqlite().getDatabaseInstance();

    // Clave de compatibilidad: producto + lote + ubicación de origen.
    final matchWhere =
        '${ProductosPedidosTable.columnPedidoId} = ? AND '
        '${ProductosPedidosTable.columnType} = ? AND '
        '${ProductosPedidosTable.columnId} != ? AND '
        '${ProductosPedidosTable.columnIdProduct} = ? AND '
        'IFNULL(${ProductosPedidosTable.columnLoteId}, 0) = IFNULL(?, 0) AND '
        'IFNULL(${ProductosPedidosTable.columnBarcodeLocation}, \'\') = IFNULL(?, \'\')';
    final matchArgs = [
      pedidoId,
      type,
      packedRowId,
      idProduct,
      loteId,
      barcodeLocation,
    ];

    await db.transaction((txn) async {
      // La fila que estaba en "listo"/paquetes se elimina siempre.
      await txn.delete(
        t,
        where: '${ProductosPedidosTable.columnId} = ?',
        whereArgs: [packedRowId],
      );

      // Lo que el operario ya separó y todavía no empaca.
      final enProcesoResult = await txn.rawQuery(
        'SELECT SUM(CASE WHEN ${ProductosPedidosTable.columnQuantitySeparate} > 0 '
        'THEN ${ProductosPedidosTable.columnQuantitySeparate} '
        'ELSE ${ProductosPedidosTable.columnQuantity} END) as total '
        'FROM $t WHERE $matchWhere '
        'AND ${ProductosPedidosTable.columnIsSeparate} = 1 '
        'AND (${ProductosPedidosTable.columnIsPackage} IS NULL OR ${ProductosPedidosTable.columnIsPackage} = 0)',
        matchArgs,
      );
      final enProceso =
          (enProcesoResult.first['total'] as num?)?.toDouble() ?? 0.0;
      final pendingQty = apiQuantity - enProceso;

      final pendientes = await txn.query(
        t,
        columns: [ProductosPedidosTable.columnId],
        where:
            '$matchWhere AND '
            '(${ProductosPedidosTable.columnIsSeparate} IS NULL OR ${ProductosPedidosTable.columnIsSeparate} = 0) AND '
            '(${ProductosPedidosTable.columnIsPackage} IS NULL OR ${ProductosPedidosTable.columnIsPackage} = 0)',
        whereArgs: matchArgs,
        orderBy: ProductosPedidosTable.columnId,
      );

      debugPrint(
        '↩️ desempaque producto=$idProduct lote=$loteId ubicacion=$barcodeLocation '
        'api=$apiQuantity enProceso=$enProceso → porHacer=$pendingQty '
        '| compatibles=${pendientes.length}',
      );

      if (pendingQty <= 0) return; // nada que devolver a "por hacer"

      if (pendientes.isEmpty) {
        // Sin fila compatible: entra como nueva con los datos de la respuesta.
        await txn.insert(
          t,
          {
            ...apiRow,
            ProductosPedidosTable.columnQuantity: pendingQty,
            ProductosPedidosTable.columnType: type,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        return;
      }

      // Hay compatible: se le recalcula la cantidad y las demás se descartan.
      final keepId = pendientes.first[ProductosPedidosTable.columnId] as int;
      await txn.update(
        t,
        {ProductosPedidosTable.columnQuantity: pendingQty},
        where: '${ProductosPedidosTable.columnId} = ?',
        whereArgs: [keepId],
      );

      if (pendientes.length > 1) {
        final extras = pendientes
            .skip(1)
            .map((r) => r[ProductosPedidosTable.columnId] as int)
            .toList();
        final placeholders = List.filled(extras.length, '?').join(',');
        await txn.delete(
          t,
          where: '${ProductosPedidosTable.columnId} IN ($placeholders)',
          whereArgs: extras,
        );
      }
    });
  }

  // Suma la cantidad separada de todos los rows ya procesados (is_separate=1) de un producto.
  // Se usa para reconciliar la cantidad pendiente cuando llegan datos frescos de la API.
  Future<double> getTotalSeparatedQtyByMove(
    int pedidoId,
    int idMove,
    String type,
  ) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final result = await db.rawQuery(
        'SELECT SUM(${ProductosPedidosTable.columnQuantitySeparate}) as total '
        'FROM ${ProductosPedidosTable.tableName} '
        'WHERE ${ProductosPedidosTable.columnPedidoId} = ? '
        'AND ${ProductosPedidosTable.columnIdMove} = ? '
        'AND ${ProductosPedidosTable.columnType} = ? '
        'AND ${ProductosPedidosTable.columnIsSeparate} = 1 '
        'AND ${ProductosPedidosTable.columnIsSelected} = 1 '
        'AND ${ProductosPedidosTable.columnQuantitySeparate} IS NOT NULL '
        'AND ${ProductosPedidosTable.columnQuantitySeparate} > 0 '
        'AND ${ProductosPedidosTable.columnTimeSeparateStart} IS NOT NULL '
        'AND ${ProductosPedidosTable.columnIsQuantityIsOk} = 1',
        [pedidoId, idMove, type],
      );
      if (result.isNotEmpty && result.first['total'] != null) {
        return (result.first['total'] as num).toDouble();
      }
      return 0.0;
    } catch (e, s) {
      debugPrint('Error getTotalSeparatedQtyByMove: $e ==> $s');
      return 0.0;
    }
  }

  // Actualiza la cantidad del row pendiente (is_certificate IS NULL) tras reconciliación.
  Future<int> updatePendingProductQuantity(
    int pedidoId,
    int idMove,
    double newQuantity,
    String type,
  ) async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final int rows = await db.rawUpdate(
        'UPDATE ${ProductosPedidosTable.tableName} '
        'SET ${ProductosPedidosTable.columnQuantity} = ? '
        'WHERE ${ProductosPedidosTable.columnPedidoId} = ? '
        'AND ${ProductosPedidosTable.columnIdMove} = ? '
        'AND ${ProductosPedidosTable.columnType} = ? '
        'AND ${ProductosPedidosTable.columnIsCertificate} IS NULL',
        [newQuantity, pedidoId, idMove, type],
      );
      debugPrint(
        '✅ updatePendingProductQuantity: idMove=$idMove, qty=$newQuantity, rows=$rows',
      );
      return rows;
    } catch (e, s) {
      debugPrint('Error updatePendingProductQuantity: $e ==> $s');
      return 0;
    }
  }
}
