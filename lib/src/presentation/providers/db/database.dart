import 'package:wms_app/core/services/session_manager.dart';
// ignore_for_file: avoid_print, depend_on_referenced_packages, unnecessary_string_interpolations, unnecessary_brace_in_string_interps, unrelated_type_equality_checks, unnecessary_null_comparison, prefer_conditional_assignment

import 'package:flutter/material.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_categories_orden_conteo/categories_orden_repository.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_categories_orden_conteo/categories_orden_table.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_ordenes/orden_repository.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_ordenes/orden_table.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_products_ordenes_conteo/product_orden_conteo_repository.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_products_ordenes_conteo/product_orden_conteo_table.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_productos_conteo/productos_conteo_repository.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_productos_conteo/productos_conteo_table.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_ubicaciones_orden_conteo/ubicaciones_conteo_repository.dart';
import 'package:wms_app/src/presentation/providers/db/conteo/tbl_ubicaciones_orden_conteo/ubicaciones_conteo_table.dart';
import 'package:wms_app/src/presentation/providers/db/devoluciones/tbl_product/product_devolucion_repository.dart';
import 'package:wms_app/src/presentation/providers/db/devoluciones/tbl_product/product_devolucion_table.dart';
import 'package:wms_app/src/presentation/providers/db/expedition/tbl_expedicion_items/expedicion_items_repository.dart';
import 'package:wms_app/src/presentation/providers/db/expedition/tbl_expedicion_items/expedicion_items_table.dart';
import 'package:wms_app/src/presentation/providers/db/expedition/tbl_expedicion_items_sueltos/expedicion_items_sueltos_repository.dart';
import 'package:wms_app/src/presentation/providers/db/expedition/tbl_expedicion_items_sueltos/expedicion_items_sueltos_table.dart';
import 'package:wms_app/src/presentation/providers/db/expedition/tbl_expedicion_paquetes/expedicion_paquetes_repository.dart';
import 'package:wms_app/src/presentation/providers/db/expedition/tbl_expedicion_paquetes/expedicion_paquetes_table.dart';
import 'package:wms_app/src/presentation/providers/db/expedition/tbl_expedicion_pedidos/expedicion_pedidos_repository.dart';
import 'package:wms_app/src/presentation/providers/db/expedition/tbl_expedicion_pedidos/expedicion_pedidos_table.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion_multiusuario/tbl_recepcion_session_pool/recepcion_session_pool_repository.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion_multiusuario/tbl_recepcion_session_pool/recepcion_session_pool_table.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion_multiusuario/tbl_recepcion_sessions/recepcion_sessions_repository.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion_multiusuario/tbl_recepcion_sessions/recepcion_sessions_table.dart';
import 'package:wms_app/src/presentation/providers/db/transferencia_multiusuario/tbl_transferencia_sessions/transferencia_sessions_repository.dart';
import 'package:wms_app/src/presentation/providers/db/transferencia_multiusuario/tbl_transferencia_sessions/transferencia_sessions_table.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_barcode/barcodes_inventario_repository.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_barcode/barcodes_inventario_table.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_product/product_inventario_repository.dart';
import 'package:wms_app/src/presentation/providers/db/inventario/tbl_product/product_inventario_table.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_barcodes/barcodes_repository.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_barcodes/barcodes_table.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_ubicaciones/ubicaciones_repository.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_ubicaciones/ubicaciones_table.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_warehouses/tbl_warehouse_table.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_warehouses/warehouse_repository.dart';
import 'package:wms_app/src/presentation/providers/db/packing/packing_consolidade/tbl_batchs_packing_consolidate/batch_packing_repository.dart';
import 'package:wms_app/src/presentation/providers/db/packing/packing_consolidade/tbl_batchs_packing_consolidate/batch_table.dart';
import 'package:wms_app/src/presentation/providers/db/packing/packing_consolidade/tbl_pedidos_pack_consolidate/pedidos_pack_repository.dart';
import 'package:wms_app/src/presentation/providers/db/packing/packing_consolidade/tbl_pedidos_pack_consolidate/pedidos_pack_table.dart';
import 'package:wms_app/src/presentation/providers/db/packing/packing_pedido/tbl_packing_pedido/packing_pedido_repository.dart';
import 'package:wms_app/src/presentation/providers/db/packing/packing_pedido/tbl_packing_pedido/packing_pedido_table.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_batchs_packing/batch_packing_repository.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_batchs_packing/batch_table.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_package_pack/package_repository.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_package_pack/package_table.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_products_pedido/productos_pedido_pack_repository.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_products_pedido/productos_pedido_pack_table.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_batch/batch_picking_repository.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_batch/batch_picking_table.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_batch/batch_origin_table.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_configurations/configuration_repository.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_configurations/configuration_table.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_novedades/novedades_repoisitory.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_novedades/novedades_table.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_pedidos_pack/pedidos_pack_repository.dart';
import 'package:wms_app/src/presentation/providers/db/packing/tbl_pedidos_pack/pedidos_pack_table.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_doc_origin/doc_origin_repository.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_doc_origin/doc_origin_table.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_pick/picking_pick_repository.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_pick/picking_pick_table.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_pick_products/pick_products_repository.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_pick_products/pick_products_table.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_submuelles/submuelles_repository.dart';
import 'package:wms_app/src/presentation/providers/db/picking/tbl_submuelles/submuelles_table.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_urlrecientes/urlrecientes_repository.dart';
import 'package:wms_app/src/presentation/providers/db/others/tbl_urlrecientes/urlrecientes_table.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion/entradas/tbl_entradas/entradas_repository.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion/entradas/tbl_entradas/entradas_table.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion/entradas/tbl_entradas_batch/entrada_batch_repository.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion/entradas/tbl_entradas_batch/entrada_batch_table.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion/entradas/tbl_product_entrada/product_entrada_repository.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion/entradas/tbl_product_entrada/product_entrada_table.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion/entradas/tbl_product_entrada_batch/product_entrada_batch_table.dart';
import 'package:wms_app/src/presentation/providers/db/recepcion/entradas/tbl_product_entrada_batch/product_entrada_repository.dart';
import 'package:wms_app/src/presentation/providers/db/transferencia/create_transfer/tbl_create_transfer_products/product_create_transfer_repository.dart';
import 'package:wms_app/src/presentation/providers/db/transferencia/create_transfer/tbl_create_transfer_products/product_create_transfer_table.dart';
import 'package:wms_app/src/presentation/providers/db/transferencia/tbl_product_transferencia/product_transferencia_repository.dart';
import 'package:wms_app/src/presentation/providers/db/transferencia/tbl_product_transferencia/product_transferencia_table.dart';
import 'package:wms_app/src/presentation/providers/db/transferencia/tbl_transferencias/transferencia_repository.dart';
import 'package:wms_app/src/presentation/providers/db/transferencia/tbl_transferencias/transferencia_table.dart';
import 'package:wms_app/src/presentation/providers/db/devoluciones/tbl_terceros/terceros_table.dart';
import 'package:wms_app/src/presentation/providers/db/devoluciones/tbl_terceros/terceros_repository.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/BatchWithProducts_model.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';
import 'package:wms_app/features/picking_cluster/data/models/pedido_validate_model.dart';
import 'package:wms_app/features/picking_cluster/data/models/zona_trabajo_model.dart';

import 'package:sqflite/sqflite.dart';

class DataBaseSqlite {
  static final DataBaseSqlite _instance = DataBaseSqlite._internal();
  factory DataBaseSqlite() => _instance;
  DataBaseSqlite._internal();

  static Database? _database;

  Future<Database?> get database async {
    if (_database != null) return _database;
    _database = await initDB();
    return _database;
  }

  // Método para inicializar la base de datos si no está inicializada
  Future<Database> initDB() async {
    if (_database != null) return _database!;

    _database = await openDatabase(
      'wmsapp.db',
      version: 85,
      onConfigure: (db) async {
        try {
          // ✅ CORRECCIÓN: Usamos rawQuery porque este PRAGMA devuelve el valor "wal"
          await db.rawQuery('PRAGMA journal_mode = WAL;');
          // Este usualmente no retorna, pero por seguridad puedes usar execute o rawQuery
          await db.execute('PRAGMA synchronous = NORMAL;');
          // Este tampoco retorna filas
          await db.execute('PRAGMA cache_size = -65536;'); // 64 MB
          await db.execute('PRAGMA temp_store = MEMORY;');
        } catch (e) {
          debugPrint("Error configurando PRAGMA: $e");
        }
      },
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
    return _database!;
  }

  Future<void> _createDB(Database db, int version) async {
    //* tabla de batchs de packing
    await db.execute(BatchPackingTable.createTable());
    //*tabla de productos de un pedido de packing
    await db.execute(ProductosPedidosTable.createTable());
    //*tabla de barcodes de los productos
    await db.execute(BarcodesPackagesTable.createTable());
    //* tabla de paquetes de packing
    await db.execute(PackagesTable.createTable());
    //* tabla de batchs de picking
    await db.execute(BatchPickingTable.createTable());
    //* tabla de pedidos de packing
    await db.execute(PedidosPackingTable.createTable());
    //tabla de configuracion del usuario
    await db.execute(ConfigurationsTable.createTable());
    //tabla de urls recientes
    await db.execute(UrlsRecientesTable.createTable());
    //tabla para submuelles
    await db.execute(SubmuellesTable.createTable());
    //tabla para novedades
    await db.execute(NovedadesTable.createTable());
    //tabla para las entradas de mercancia
    await db.execute(ProductRecepcionTable.createTable());
    //tabla para las entradas de mercancia
    await db.execute(EntradasRepeccionTable.createTable());
    //tabla para las transferencias
    await db.execute(TransferenciaTable.createTable());
    //tabla para los productos de una transferencia
    await db.execute(ProductTransferenciaTable.createTable());
    //table para las ubicaciones
    await db.execute(UbicacionesTable.createTable());
    //table para las barcodes inventario
    await db.execute(BarcodesInventarioTable.createTable());
    //table para las producto de inventario
    await db.execute(ProductInventarioTable.createTable());
    //tabla para crear los almacenes
    await db.execute(WarehouseTable.createTable());
    //table de documentos de origen de picking
    await db.execute(DocOriginTable.createTable());
    //tabla de picking por pick
    await db.execute(PickingPickTable.createTable());
    //tabla de productos por pick
    await db.execute(PickProductsTable.createTable());
    //tabla de recepciones por batch
    await db.execute(EntradaBatchTable.createTable());
    //tabal de productos de recepcion por batch
    await db.execute(ProductRecepcionBatchTable.createTable());
    //tabla de pedidos por packing
    await db.execute(PedidoPackTable.createTable());
    //tabla de prductos de una devolucion
    await db.execute(ProductDevolucionTable.createTable());
    //tabla de terceros de una devolucion
    await db.execute(TercerosTable.createTable());
    // tabla de ordenes de conteo
    await db.execute(OrdenTable.createTable());

    //tabla de productos de un conteo
    await db.execute(ProductosOrdenConteoTable.createTable());

    //* tabla de categorias de un conteo
    await db.execute(CategoriasConteoTable.createTable());

    //* tabla de ubicaciones de un conteo
    await db.execute(UbicacionesConteoTable.createTable());

    //* tabla de productos permitidos de un conteo (allowed_products)
    await db.execute(ProductosConteoTable.createTable());

    //*tabla de los productos para crear una transferencia
    await db.execute(ProductCreateTransferTable.createTable());

    //* tabla de productos de un batch packing consolidade
    await db.execute(BatchPackingConsolidateTable.createTable());

    await db.execute(PedidosPackingConsolidateTable.createTable());

    //* tablas del módulo de expedición (pedidos, paquetes, items)
    await db.execute(ExpedicionPedidosTable.createTable());
    await db.execute(ExpedicionPaquetesTable.createTable());
    await db.execute(ExpedicionItemsTable.createTable());
    await db.execute(ExpedicionItemsSueltosTable.createTable());

    //* tablas de recepción multiusuario (sesiones + pool de productos libres)
    await db.execute(RecepcionSessionsTable.createTable());
    await db.execute(RecepcionSessionPoolTable.createTable());

    //* tabla de transferencia multiusuario (sesiones)
    await db.execute(TransferenciaSessionsTable.createTable());

    // tabla de historial de conversación del asistente IA
    await db.execute('''
      CREATE TABLE tbl_ia_historial (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        role TEXT NOT NULL,
        text TEXT NOT NULL,
        timestamp INTEGER NOT NULL
      )
    ''');

    //* tabla de productos de un batch picking
    await db.execute(_createBatchProductsSql('tblbatch_products'));

    await db.execute('''
      CREATE TABLE tblbatch_pedidos_validate (
        batch_id INTEGER,
        name_pedido TEXT,
        id_picking INTEGER,
        id_pedido INTEGER,
        muelle TEXT,
        id_muelle INTEGER,
        barcode_muelle TEXT,
        is_validated INTEGER,
        secuencia_wms TEXT,
        placa_wms TEXT,
        consolidado_wms TEXT,
        FOREIGN KEY (batch_id) REFERENCES tblbatchs (id)
      )
    ''');

    await db.execute(_createZonasTrabajoSql);

    // tabla de tipos de empaque
    await db.execute('''
      CREATE TABLE tbl_packaging_types (
        id INTEGER PRIMARY KEY,
        name TEXT,
        barcode TEXT,
        max_weight REAL,
        height REAL,
        width REAL,
        packaging_length REAL,
        tamaño TEXT,
        transportista TEXT
      )
    ''');

    await crearIndices(db);
  }

  /// Tablas legacy con índices y, para las que tienen índice único, las
  /// columnas que lo forman (para limpiar duplicados antes de crearlo).
  @visibleForTesting
  static List<({String tabla, List<String> indices, List<String> unico})>
  get tablasConIndices => [
    (
      tabla: UbicacionesTable.tableName,
      indices: UbicacionesTable.indices,
      unico: const [],
    ),
    (
      tabla: BarcodesInventarioTable.tableName,
      indices: BarcodesInventarioTable.indices,
      unico: const [
        BarcodesInventarioTable.columnIdProduct,
        BarcodesInventarioTable.columnBarcode,
      ],
    ),
    (
      tabla: ProductInventarioTable.tableName,
      indices: ProductInventarioTable.indices,
      unico: const [],
    ),
    (
      tabla: BarcodesPackagesTable.tableName,
      indices: BarcodesPackagesTable.indices,
      unico: const [
        BarcodesPackagesTable.columnBatchId,
        BarcodesPackagesTable.columnIdMove,
        BarcodesPackagesTable.columnIdProduct,
        BarcodesPackagesTable.columnBarcode,
        BarcodesPackagesTable.columnBarcodeType,
      ],
    ),
    (
      tabla: ProductDevolucionTable.tableName,
      indices: ProductDevolucionTable.indices,
      unico: const [
        ProductDevolucionTable.columnProductId,
        ProductDevolucionTable.columnLotId,
      ],
    ),
    (
      tabla: ExpedicionPedidosTable.tableName,
      indices: ExpedicionPedidosTable.indices,
      unico: const [],
    ),
    (
      tabla: ExpedicionPaquetesTable.tableName,
      indices: ExpedicionPaquetesTable.indices,
      unico: const [],
    ),
    (
      tabla: ExpedicionItemsTable.tableName,
      indices: ExpedicionItemsTable.indices,
      unico: const [],
    ),
    (
      tabla: ExpedicionItemsSueltosTable.tableName,
      indices: ExpedicionItemsSueltosTable.indices,
      unico: const [],
    ),
    (
      tabla: RecepcionSessionPoolTable.tableName,
      indices: RecepcionSessionPoolTable.indices,
      unico: const [],
    ),
    (
      tabla: TercerosTable.tableName,
      indices: TercerosTable.indices,
      unico: const [],
    ),
  ];

  /// Crea los índices de las tablas legacy, uno por `execute` (en Android un
  /// `execute` con varias sentencias corre solo la primera: por eso hasta la
  /// v67 ningún índice llegó a crearse). Con [limpiarDuplicados] antes de cada
  /// índice único se borran las filas repetidas (queda la más reciente), que
  /// se acumularon mientras el índice no existía. Un índice que falle no
  /// impide crear los demás.
  @visibleForTesting
  static Future<void> crearIndices(
    DatabaseExecutor db, {
    bool limpiarDuplicados = false,
  }) async {
    for (final t in tablasConIndices) {
      try {
        if (limpiarDuplicados && t.unico.isNotEmpty) {
          final cols = t.unico.join(', ');
          final borradas = await db.rawDelete(
            'DELETE FROM ${t.tabla} WHERE rowid NOT IN '
            '(SELECT MAX(rowid) FROM ${t.tabla} GROUP BY $cols)',
          );
          if (borradas > 0) {
            debugPrint('🧹 ${t.tabla}: $borradas filas duplicadas borradas');
          }
        }
        for (final sql in t.indices) {
          await db.execute(sql);
        }
      } catch (e) {
        debugPrint('Error creando índices de ${t.tabla}: $e');
      }
    }
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    // Migración para la versión 9

    if (oldVersion < 20) {
      //añadir campo de allow_move_excess en la tabla de configuraciones
      try {
        await db.execute('''
          ALTER TABLE tblconfigurations
          ADD COLUMN allow_move_excess_production INTEGER;
        ''');
      } catch (e) {
        debugPrint("Error actualizando tblconfigurations: $e");
      }
    }

    if (oldVersion < 21) {
      //añadir campo de pedido y pedido_id en la tabla de tblbatch_products
      try {
        await db.execute('''
          ALTER TABLE tblbatch_products
          ADD COLUMN pedido TEXT;
          ADD COLUMN pedido_id INTEGER;
        ''');
      } catch (e) {
        debugPrint("Error actualizando tblbatch_products: $e");
      }
    }

    if (oldVersion < 22) {
      //añadir tabla de pedidos validate
      try {
        await db.execute('''
          CREATE TABLE tblbatch_pedidos_validate (
            batch_id INTEGER,
            name_pedido TEXT,
            id_picking INTEGER,
            id_pedido INTEGER,
            muelle TEXT,
            id_muelle INTEGER,
            barcode_muelle TEXT,
            is_validated INTEGER,
            FOREIGN KEY (batch_id) REFERENCES tblbatchs (id)
          )
        ''');

        //añadimos en la tabla: tbl_pedido_pack la varibale columnConfigPacking
        try {
          await db.execute('''
          ALTER TABLE ${PedidoPackTable.tableName}
          ADD COLUMN ${PedidoPackTable.columnConfigPacking} TEXT;
        ''');
        } catch (e) {
          debugPrint("Error actualizando tbl_pedido_pack: $e");
        }
      } catch (e) {
        debugPrint("Error actualizando tblbatch_pedidos_validate: $e");
      }
    }

    if (oldVersion < 24) {
      try {
        await db.execute('''
          CREATE TABLE tbl_packaging_types (
            id INTEGER PRIMARY KEY,
            name TEXT,
            barcode TEXT,
            max_weight REAL,
            height REAL,
            width REAL,
            packaging_length REAL,
            tamaño TEXT,
            transportista TEXT
          )
        ''');
      } catch (e) {
        debugPrint("Error actualizando tbl_packaging_types: $e");
      }
    }

    if (oldVersion < 25) {
      try {
        await db.execute(TercerosTable.createTable());
      } catch (e) {
        debugPrint("Error actualizando a v25 (TercerosTable): $e");
      }
    }

    if (oldVersion < 26) {
      //añadir los nuevos campos de la tabla de paquetes
      try {
        await db.execute('''
          ALTER TABLE ${PackagesTable.tableName}
          ADD COLUMN ${PackagesTable.columnPackingBarcode} VARCHAR(255);
          ADD COLUMN ${PackagesTable.columnLocationDestId} INTEGER;
          ADD COLUMN ${PackagesTable.columnLocationDestName} VARCHAR(255);
          ADD COLUMN ${PackagesTable.columnLocationDestBarcode} VARCHAR(255);
        ''');
      } catch (e) {
        debugPrint("Error actualizando a v26 (PackagesTable): $e");
      }
    }

    if (oldVersion < 27) {
      try {
        await db.execute('''
          ALTER TABLE ${ConfigurationsTable.tableName}
          ADD COLUMN ${ConfigurationsTable.columnAllowPriorExpirationDate} INTEGER;
        ''');
      } catch (e) {
        debugPrint(
          "Error actualizando a v27 columnAllowPriorExpirationDate: $e",
        );
      }
      try {
        await db.execute('''
          ALTER TABLE ${ConfigurationsTable.tableName}
          ADD COLUMN ${ConfigurationsTable.columnManageExpirationDateWithoutLot} INTEGER;
        ''');
      } catch (e) {
        debugPrint(
          "Error actualizando a v27 columnManageExpirationDateWithoutLot: $e",
        );
      }
    }

    if (oldVersion < 28) {
      // Recrear tblbatch_products: quitar id como PRIMARY KEY,
      // agregar row_id AUTOINCREMENT y UNIQUE(id_product, batch_id, id_move)
      // para permitir productos con mismo id de Odoo pero distinto id_move
      try {
        await db.execute('''
          CREATE TABLE tblbatch_products_new (
            row_id INTEGER PRIMARY KEY AUTOINCREMENT,
            id INTEGER,
            type TEXT,
            pedido TEXT,
            pedido_id INTEGER,
            id_product INTEGER,
            batch_id INTEGER,
            expire_date VARCHAR(255),
            product_id INTEGER,
            picking_id TEXT,
            lot_id TEXT,
            lote_id INTEGER,
            id_move INTEGER,
            location_id TEXT,
            location_dest_id TEXT,
            id_location_dest INTEGER,
            quantity INTEGER,
            barcode TEXT,
            rimoval_priority INTEGER,
            barcode_location_dest TEXT,
            barcode_location TEXT,
            quantity_separate INTEGER,
            is_selected INTEGER,
            is_separate INTEGER,
            is_pending INTEGER,
            order_product INTEGER,
            time_separate DECIMAL(10,2),
            time_separate_start VARCHAR(255),
            time_separate_end VARCHAR(255),
            origin VARCHAR(255),
            observation TEXT,
            unidades TEXT,
            weight INTEGER,
            is_muelle INTEGER,
            muelle_id INTEGER,
            is_location_is_ok INTEGER,
            product_tracking TEXT,
            product_is_ok INTEGER,
            is_quantity_is_ok INTEGER,
            location_dest_is_ok INTEGER,
            fecha_transaccion VARCHAR(255),
            is_send_odoo INTEGER,
            is_send_odoo_date VARCHAR(255),
            UNIQUE(id_product, batch_id, id_move),
            FOREIGN KEY (batch_id) REFERENCES tblbatchs (id)
          )
        ''');

        await db.execute('''
          INSERT INTO tblbatch_products_new (
            id, type, pedido, pedido_id, id_product, batch_id, expire_date,
            product_id, picking_id, lot_id, lote_id, id_move, location_id,
            location_dest_id, id_location_dest, quantity, barcode, rimoval_priority,
            barcode_location_dest, barcode_location, quantity_separate, is_selected,
            is_separate, is_pending, order_product, time_separate, time_separate_start,
            time_separate_end, origin, observation, unidades, weight, is_muelle,
            muelle_id, is_location_is_ok, product_tracking, product_is_ok,
            is_quantity_is_ok, location_dest_is_ok, fecha_transaccion,
            is_send_odoo, is_send_odoo_date
          )
          SELECT
            id, type, pedido, pedido_id, id_product, batch_id, expire_date,
            product_id, picking_id, lot_id, lote_id, id_move, location_id,
            location_dest_id, id_location_dest, quantity, barcode, rimoval_priority,
            barcode_location_dest, barcode_location, quantity_separate, is_selected,
            is_separate, is_pending, order_product, time_separate, time_separate_start,
            time_separate_end, origin, observation, unidades, weight, is_muelle,
            muelle_id, is_location_is_ok, product_tracking, product_is_ok,
            is_quantity_is_ok, location_dest_is_ok, fecha_transaccion,
            is_send_odoo, is_send_odoo_date
          FROM tblbatch_products
        ''');

        await db.execute('DROP TABLE tblbatch_products');
        await db.execute(
          'ALTER TABLE tblbatch_products_new RENAME TO tblbatch_products',
        );
      } catch (e) {
        debugPrint("Error actualizando a v28 (tblbatch_products): $e");
      }
    }
    //para la version 29 show_button_validate_cluster_picking

    if (oldVersion < 29) {
      try {
        await db.execute('''
        ALTER TABLE tblconfigurations 
        ADD COLUMN show_button_validate_cluster_picking INTEGER
      ''');
      } catch (e) {
        debugPrint("Error actualizando a v29 (tblconfigurations): $e");
      }
    }

    if (oldVersion < 30) {
      try {
        await db.execute('''
        ALTER TABLE tblUbicaciones
        ADD COLUMN is_a_dock_alter INTEGER
      ''');
      } catch (e) {
        debugPrint("Error actualizando a v30 (tblUbicaciones): $e");
      }
    }

    if (oldVersion < 31) {
      // Migración defensiva: garantiza columnas que pudieron fallar en migraciones
      // anteriores por el bug de múltiples statements en un solo execute()
      final columnsToEnsure = {
        ConfigurationsTable.columnAllowPriorExpirationDate: 'INTEGER',
        ConfigurationsTable.columnManageExpirationDateWithoutLot: 'INTEGER',
        ConfigurationsTable.columnShowButtonValidateClusterPicking: 'INTEGER',
      };
      for (final entry in columnsToEnsure.entries) {
        try {
          await db.execute('''
            ALTER TABLE ${ConfigurationsTable.tableName}
            ADD COLUMN ${entry.key} ${entry.value}
          ''');
        } catch (e) {
          // Columna ya existe, ignorar
        }
      }
    }

    if (oldVersion < 32) {
      try {
        await db.execute('''
          CREATE TABLE tbl_ia_historial (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            role TEXT NOT NULL,
            text TEXT NOT NULL,
            timestamp INTEGER NOT NULL
          )
        ''');
      } catch (e) {
        debugPrint("Error actualizando a v32 (tbl_ia_historial): $e");
      }
    }

    if (oldVersion < 33) {
      // Recrear tbl_pick_products: quitar id como PRIMARY KEY,
      // agregar row_id AUTOINCREMENT y UNIQUE(id_product, batch_id, id_move)
      // para permitir productos con mismo id de Odoo pero distinto id_move
      try {
        await db.execute('''
          CREATE TABLE tbl_pick_products_new (
            ${PickProductsTable.columnRowId} INTEGER PRIMARY KEY AUTOINCREMENT,
            ${PickProductsTable.columnId} INTEGER,
            ${PickProductsTable.columnIdProduct} INTEGER,
            ${PickProductsTable.columnBatchId} INTEGER,
            ${PickProductsTable.columnExpireDate} VARCHAR(255),
            ${PickProductsTable.columnProductId} INTEGER,
            ${PickProductsTable.columnPickingId} TEXT,
            ${PickProductsTable.columnLote} TEXT,
            ${PickProductsTable.columnLoteId} INTEGER,
            ${PickProductsTable.columnIdMove} INTEGER,
            ${PickProductsTable.columnLocationId} TEXT,
            ${PickProductsTable.columnLocationDestId} TEXT,
            ${PickProductsTable.columnIdLocationDest} INTEGER,
            ${PickProductsTable.columnQuantity} REAL,
            ${PickProductsTable.columnBarcode} TEXT,
            ${PickProductsTable.columnRimovalPriority} INTEGER,
            ${PickProductsTable.columnBarcodeLocationDest} TEXT,
            ${PickProductsTable.columnBarcodeLocation} TEXT,
            ${PickProductsTable.columnQuantitySeparate} REAL,
            ${PickProductsTable.columnIsSelected} INTEGER,
            ${PickProductsTable.columnIsSeparate} INTEGER,
            ${PickProductsTable.columnIsPending} INTEGER,
            ${PickProductsTable.columnOrderProduct} INTEGER,
            ${PickProductsTable.columnTimeSeparate} DECIMAL(10,2),
            ${PickProductsTable.columnTimeSeparateStart} VARCHAR(255),
            ${PickProductsTable.columnTimeSeparateEnd} VARCHAR(255),
            ${PickProductsTable.columnOrigin} VARCHAR(255),
            ${PickProductsTable.columnObservation} TEXT,
            ${PickProductsTable.columnUnidades} TEXT,
            ${PickProductsTable.columnWeight} REAL,
            ${PickProductsTable.columnIsMuelle} INTEGER,
            ${PickProductsTable.columnMuelleId} INTEGER,
            ${PickProductsTable.columnIsLocationIsOk} INTEGER,
            ${PickProductsTable.columnProductIsOk} INTEGER,
            ${PickProductsTable.columnIsQuantityIsOk} INTEGER,
            ${PickProductsTable.columnLocationDestIsOk} INTEGER,
            ${PickProductsTable.columnFechaTransaccion} VARCHAR(255),
            ${PickProductsTable.columnIsSendOdoo} INTEGER,
            ${PickProductsTable.columnIsSendOdooDate} VARCHAR(255),
            ${PickProductsTable.columnProductCode} TEXT,
            ${PickProductsTable.columnProductTracking} TEXT,
            ${PickProductsTable.columnTypePick} TEXT,
            UNIQUE(${PickProductsTable.columnIdProduct}, ${PickProductsTable.columnBatchId}, ${PickProductsTable.columnIdMove}),
            FOREIGN KEY (${PickProductsTable.columnBatchId}) REFERENCES tbl_picking_pick (id)
          )
        ''');

        await db.execute('''
          INSERT INTO tbl_pick_products_new (
            ${PickProductsTable.columnId},
            ${PickProductsTable.columnIdProduct},
            ${PickProductsTable.columnBatchId},
            ${PickProductsTable.columnExpireDate},
            ${PickProductsTable.columnProductId},
            ${PickProductsTable.columnPickingId},
            ${PickProductsTable.columnLote},
            ${PickProductsTable.columnLoteId},
            ${PickProductsTable.columnIdMove},
            ${PickProductsTable.columnLocationId},
            ${PickProductsTable.columnLocationDestId},
            ${PickProductsTable.columnIdLocationDest},
            ${PickProductsTable.columnQuantity},
            ${PickProductsTable.columnBarcode},
            ${PickProductsTable.columnRimovalPriority},
            ${PickProductsTable.columnBarcodeLocationDest},
            ${PickProductsTable.columnBarcodeLocation},
            ${PickProductsTable.columnQuantitySeparate},
            ${PickProductsTable.columnIsSelected},
            ${PickProductsTable.columnIsSeparate},
            ${PickProductsTable.columnIsPending},
            ${PickProductsTable.columnOrderProduct},
            ${PickProductsTable.columnTimeSeparate},
            ${PickProductsTable.columnTimeSeparateStart},
            ${PickProductsTable.columnTimeSeparateEnd},
            ${PickProductsTable.columnOrigin},
            ${PickProductsTable.columnObservation},
            ${PickProductsTable.columnUnidades},
            ${PickProductsTable.columnWeight},
            ${PickProductsTable.columnIsMuelle},
            ${PickProductsTable.columnMuelleId},
            ${PickProductsTable.columnIsLocationIsOk},
            ${PickProductsTable.columnProductIsOk},
            ${PickProductsTable.columnIsQuantityIsOk},
            ${PickProductsTable.columnLocationDestIsOk},
            ${PickProductsTable.columnFechaTransaccion},
            ${PickProductsTable.columnIsSendOdoo},
            ${PickProductsTable.columnIsSendOdooDate},
            ${PickProductsTable.columnProductCode},
            ${PickProductsTable.columnProductTracking},
            ${PickProductsTable.columnTypePick}
          )
          SELECT
            ${PickProductsTable.columnId},
            ${PickProductsTable.columnIdProduct},
            ${PickProductsTable.columnBatchId},
            ${PickProductsTable.columnExpireDate},
            ${PickProductsTable.columnProductId},
            ${PickProductsTable.columnPickingId},
            ${PickProductsTable.columnLote},
            ${PickProductsTable.columnLoteId},
            ${PickProductsTable.columnIdMove},
            ${PickProductsTable.columnLocationId},
            ${PickProductsTable.columnLocationDestId},
            ${PickProductsTable.columnIdLocationDest},
            ${PickProductsTable.columnQuantity},
            ${PickProductsTable.columnBarcode},
            ${PickProductsTable.columnRimovalPriority},
            ${PickProductsTable.columnBarcodeLocationDest},
            ${PickProductsTable.columnBarcodeLocation},
            ${PickProductsTable.columnQuantitySeparate},
            ${PickProductsTable.columnIsSelected},
            ${PickProductsTable.columnIsSeparate},
            ${PickProductsTable.columnIsPending},
            ${PickProductsTable.columnOrderProduct},
            ${PickProductsTable.columnTimeSeparate},
            ${PickProductsTable.columnTimeSeparateStart},
            ${PickProductsTable.columnTimeSeparateEnd},
            ${PickProductsTable.columnOrigin},
            ${PickProductsTable.columnObservation},
            ${PickProductsTable.columnUnidades},
            ${PickProductsTable.columnWeight},
            ${PickProductsTable.columnIsMuelle},
            ${PickProductsTable.columnMuelleId},
            ${PickProductsTable.columnIsLocationIsOk},
            ${PickProductsTable.columnProductIsOk},
            ${PickProductsTable.columnIsQuantityIsOk},
            ${PickProductsTable.columnLocationDestIsOk},
            ${PickProductsTable.columnFechaTransaccion},
            ${PickProductsTable.columnIsSendOdoo},
            ${PickProductsTable.columnIsSendOdooDate},
            ${PickProductsTable.columnProductCode},
            ${PickProductsTable.columnProductTracking},
            ${PickProductsTable.columnTypePick}
          FROM ${PickProductsTable.tableName}
        ''');

        await db.execute('DROP TABLE ${PickProductsTable.tableName}');
        await db.execute(
          'ALTER TABLE tbl_pick_products_new RENAME TO ${PickProductsTable.tableName}',
        );
      } catch (e) {
        debugPrint("Error actualizando a v33 (tbl_pick_products): $e");
      }
    }

    if (oldVersion < 34) {
      try {
        await db.execute(ProductosConteoTable.createTable());
      } catch (e) {
        debugPrint("Error actualizando a v34 (tbl_productos_conteo): $e");
      }
    }

    if (oldVersion < 35) {
      try {
        await db.execute('''
        ALTER TABLE tbl_entradas_recepcion_batch
        ADD COLUMN manejo_propietario INTEGER
      ''');
        await db.execute('''
        ALTER TABLE tbl_entradas_recepcion
        ADD COLUMN manejo_propietario INTEGER
      ''');
      } catch (e) {
        debugPrint(
          "Error actualizando a v35 (tbl_entradas_recepcion_batch): $e",
        );
      }
    }
    if (oldVersion < 36) {
      try {
        await db.execute('''
        ALTER TABLE tbl_transferencias
        ADD COLUMN manejo_propietario INTEGER
      ''');
        await db.execute('''
        ALTER TABLE tbl_transferencias
        ADD COLUMN propietario TEXT
      ''');
      } catch (e) {
        debugPrint("Error actualizando a v36 (tbl_transferencias): $e");
      }
    }

    if (oldVersion < 37) {
      try {
        await db.execute('''
        ALTER TABLE tbl_entradas_recepcion
        ADD COLUMN manejo_propietario INTEGER
      ''');
      } catch (e) {
        debugPrint("Error actualizando a v37 (tbl_entradas_recepcion): $e");
      }
    }
    if (oldVersion < 38) {
      // Columnas de propietario en tblproductos_inventario — execute separados
      // porque SQLite no soporta múltiples ALTER TABLE en un solo execute().
      for (final col in [
        '${ProductInventarioTable.columnPropietario} VARCHAR(255)',
        '${ProductInventarioTable.columnIdPropietario} INTEGER',
        '${ProductInventarioTable.columnManejoPropietario} INTEGER DEFAULT 0',
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${ProductInventarioTable.tableName} ADD COLUMN $col',
          );
        } catch (_) {}
      }
    }

    if (oldVersion < 39) {
      // Columnas de propietario en tblproductos_create_transfer
      for (final col in [
        '${ProductCreateTransferTable.columnPropietario} TEXT',
        '${ProductCreateTransferTable.columnIdPropietario} INTEGER',
        '${ProductCreateTransferTable.columnManejoPropietario} INTEGER DEFAULT 0',
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${ProductCreateTransferTable.tableName} ADD COLUMN $col',
          );
        } catch (_) {}
      }
    }

    if (oldVersion < 40) {
      // Columnas de propietario en tbl_picking_pick
      for (final col in [
        '${PickingPickTable.columnPropietario} TEXT',
        '${PickingPickTable.columnManejoPropietario} INTEGER DEFAULT 0',
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${PickingPickTable.tableName} ADD COLUMN $col',
          );
        } catch (_) {}
      }
    }

    if (oldVersion < 41) {
      // Columnas de propietario en tblbatchs
      for (final col in [
        '${BatchPickingTable.columnPropietario} TEXT',
        '${BatchPickingTable.columnManejoPropietario} INTEGER DEFAULT 0',
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${BatchPickingTable.tableName} ADD COLUMN $col',
          );
        } catch (_) {}
      }
    }

    if (oldVersion < 42) {
      // Columnas de propietario en tablas de packing
      for (final entry in [
        (
          BatchPackingTable.tableName,
          BatchPackingTable.columnPropietario,
          BatchPackingTable.columnManejoPropietario,
        ),
        (
          PedidoPackTable.tableName,
          PedidoPackTable.columnPropietario,
          PedidoPackTable.columnManejoPropietario,
        ),
        (
          PedidosPackingConsolidateTable.tableName,
          PedidosPackingConsolidateTable.columnPropietario,
          PedidosPackingConsolidateTable.columnManejoPropietario,
        ),
      ]) {
        for (final col in [
          '${entry.$2} TEXT',
          '${entry.$3} INTEGER DEFAULT 0',
        ]) {
          try {
            await db.execute('ALTER TABLE ${entry.$1} ADD COLUMN $col');
          } catch (_) {}
        }
      }
    }

    if (oldVersion < 43) {
      for (final col in [
        '${BatchPackingConsolidateTable.columnPropietario} TEXT',
        '${BatchPackingConsolidateTable.columnManejoPropietario} INTEGER DEFAULT 0',
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${BatchPackingConsolidateTable.tableName} ADD COLUMN $col',
          );
        } catch (_) {}
      }
    }

    if (oldVersion < 44) {
      for (final entry in [
        (
          ProductRecepcionTable.tableName,
          ProductRecepcionTable.columnManejaSegundaUnidad,
          'INTEGER DEFAULT 0',
        ),
        (
          ProductRecepcionTable.tableName,
          ProductRecepcionTable.columnUomSegundaUnidad,
          'TEXT DEFAULT \'\'',
        ),
        (
          ProductRecepcionTable.tableName,
          ProductRecepcionTable.columnQuantitySegundaUnidad,
          'REAL DEFAULT 0.0',
        ),
        (
          ProductRecepcionBatchTable.tableName,
          ProductRecepcionBatchTable.columnManejaSegundaUnidad,
          'INTEGER DEFAULT 0',
        ),
        (
          ProductRecepcionBatchTable.tableName,
          ProductRecepcionBatchTable.columnUomSegundaUnidad,
          'TEXT DEFAULT \'\'',
        ),
        (
          ProductRecepcionBatchTable.tableName,
          ProductRecepcionBatchTable.columnQuantitySegundaUnidad,
          'REAL DEFAULT 0.0',
        ),
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${entry.$1} ADD COLUMN ${entry.$2} ${entry.$3}',
          );
        } catch (_) {}
      }
    }
    if (oldVersion < 45) {
      for (final entry in [
        (
          ProductTransferenciaTable.tableName,
          ProductTransferenciaTable.columnManejaSegundaUnidad,
          'INTEGER DEFAULT 0',
        ),
        (
          ProductTransferenciaTable.tableName,
          ProductTransferenciaTable.columnUomSegundaUnidad,
          'TEXT DEFAULT \'\'',
        ),
        (
          ProductTransferenciaTable.tableName,
          ProductTransferenciaTable.columnQuantitySegundaUnidad,
          'REAL DEFAULT 0.0',
        ),
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${entry.$1} ADD COLUMN ${entry.$2} ${entry.$3}',
          );
        } catch (_) {}
      }
    }
    if (oldVersion < 46) {
      for (final entry in [
        (
          ProductInventarioTable.tableName,
          ProductInventarioTable.columnManejaSegundaUnidad,
          'INTEGER DEFAULT 0',
        ),
        (
          ProductInventarioTable.tableName,
          ProductInventarioTable.columnUomSegundaUnidad,
          'TEXT DEFAULT \'\'',
        ),
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${entry.$1} ADD COLUMN ${entry.$2} ${entry.$3}',
          );
        } catch (_) {}
      }
    }
    if (oldVersion < 47) {
      try {
        await db.execute(
          'ALTER TABLE ${ProductCreateTransferTable.tableName} ADD COLUMN ${ProductCreateTransferTable.columnQuantitySegundaUnidad} REAL DEFAULT 0',
        );
      } catch (_) {}
    }
    if (oldVersion < 48) {
      for (final entry in [
        (
          ProductCreateTransferTable.tableName,
          ProductCreateTransferTable.columnManejaSegundaUnidad,
          'INTEGER DEFAULT 0',
        ),
        (
          ProductCreateTransferTable.tableName,
          ProductCreateTransferTable.columnUomSegundaUnidad,
          'TEXT DEFAULT \'\'',
        ),
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${entry.$1} ADD COLUMN ${entry.$2} ${entry.$3}',
          );
        } catch (_) {}
      }
    }
    if (oldVersion < 49) {
      for (final entry in [
        (
          ProductDevolucionTable.tableName,
          ProductDevolucionTable.columnManejaSegundaUnidad,
          'INTEGER DEFAULT 0',
        ),
        (
          ProductDevolucionTable.tableName,
          ProductDevolucionTable.columnUomSegundaUnidad,
          'TEXT DEFAULT \'\'',
        ),
        (
          ProductDevolucionTable.tableName,
          ProductDevolucionTable.columnQuantitySegundaUnidad,
          'REAL DEFAULT 0',
        ),
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${entry.$1} ADD COLUMN ${entry.$2} ${entry.$3}',
          );
        } catch (_) {}
      }
    }
    if (oldVersion < 50) {
      try {
        await db.execute(ExpedicionPedidosTable.createTable());
        await db.execute(ExpedicionPaquetesTable.createTable());
        await db.execute(ExpedicionItemsTable.createTable());
      } catch (e) {
        debugPrint("Error actualizando a v50 (tablas de expedición): $e");
      }
    }
    if (oldVersion < 51) {
      try {
        await db.execute(ExpedicionItemsSueltosTable.createTable());
      } catch (e) {
        debugPrint(
          "Error actualizando a v51 (tbl_expedicion_items_sueltos): $e",
        );
      }
    }
    if (oldVersion < 52) {
      // barcode pasa de INTEGER(bool) a TEXT y quantity de INTEGER a REAL.
      // La tabla se resincroniza completa en cada fetch, así que se recrea.
      try {
        await db.execute(
          'DROP TABLE IF EXISTS ${ExpedicionItemsTable.tableName}',
        );
        await db.execute(ExpedicionItemsTable.createTable());
      } catch (e) {
        debugPrint("Error actualizando a v52 (tbl_expedicion_items): $e");
      }
    }
    if (oldVersion < 53) {
      // packing_type pasa de INTEGER(bool) a TEXT (viene como string, ej.
      // "Paquete"). Tabla resincronizada completa en cada fetch, se recrea.
      try {
        await db.execute(
          'DROP TABLE IF EXISTS ${ExpedicionPaquetesTable.tableName}',
        );
        await db.execute(ExpedicionPaquetesTable.createTable());
      } catch (e) {
        debugPrint("Error actualizando a v53 (tbl_expedicion_paquetes): $e");
      }
    }
    if (oldVersion < 54) {
      // Nuevo flag local: si el pedido de expedición ya fue confirmado/
      // terminado, para no volver a mostrarlo en list_expedition_screen.
      try {
        await db.execute('''
        ALTER TABLE ${ExpedicionPedidosTable.tableName}
        ADD COLUMN ${ExpedicionPedidosTable.columnIsTerminated} INTEGER DEFAULT 0
      ''');
      } catch (e) {
        debugPrint("Error actualizando a v54 (tbl_expedicion_pedidos): $e");
      }
    }
    if (oldVersion < 55) {
      // Nuevo permiso: oculta el botón "Confirmar pedido" en expedition,
      // igual patrón que hide_validate_packing.
      try {
        await db.execute('''
        ALTER TABLE ${ConfigurationsTable.tableName}
        ADD COLUMN ${ConfigurationsTable.columnHideValidateExpedition} INTEGER
      ''');
      } catch (e) {
        debugPrint("Error actualizando a v55 (tblconfigurations): $e");
      }
    }
    if (oldVersion < 56) {
      // Nuevo permiso: habilita la selección y validación múltiple de
      // paquetes/productos sueltos en expedición.
      try {
        await db.execute('''
        ALTER TABLE ${ConfigurationsTable.tableName}
        ADD COLUMN ${ConfigurationsTable.columnAllowValidateMultiple} INTEGER
      ''');
      } catch (e) {
        debugPrint("Error actualizando a v56 (tblconfigurations): $e");
      }
    }
    if (oldVersion < 57) {
      // Nuevo permiso: oculta la acción de validar un paquete/producto suelto
      // individual dentro de la expedición.
      try {
        await db.execute('''
        ALTER TABLE ${ConfigurationsTable.tableName}
        ADD COLUMN ${ConfigurationsTable.columnHideValidateItemExpedition} INTEGER
      ''');
      } catch (e) {
        debugPrint("Error actualizando a v57 (tblconfigurations): $e");
      }
    }
    if (oldVersion < 58) {
      // Nuevos datos del backend: si el pedido de expedición ya generó una
      // backorder (mismo patrón que tbl_packing_pedido/backorder_id).
      try {
        await db.execute('''
        ALTER TABLE ${ExpedicionPedidosTable.tableName}
        ADD COLUMN ${ExpedicionPedidosTable.columnBackorderId} INTEGER DEFAULT 0
      ''');
      } catch (e) {
        debugPrint(
          "Error actualizando a v58 (tbl_expedicion_pedidos.backorder_id): $e",
        );
      }
      try {
        await db.execute('''
        ALTER TABLE ${ExpedicionPedidosTable.tableName}
        ADD COLUMN ${ExpedicionPedidosTable.columnBackorderName} TEXT
      ''');
      } catch (e) {
        debugPrint(
          "Error actualizando a v58 (tbl_expedicion_pedidos.backorder_name): $e",
        );
      }
    }
    if (oldVersion < 59) {
      // tbl_entradas_recepcion: columnas agregadas al createTable() en su
      // momento (maneja_temperatura, temperatura, type, propietario,
      // create_backorder) nunca tuvieron su ALTER TABLE correspondiente para
      // dispositivos que ya tenían la tabla creada — solo manejo_propietario
      // se migró (v35/v37). Resultado: en esos dispositivos insertEntrada()
      // fallaba con "no such column" de forma silenciosa y la lista de
      // recepciones quedaba vacía sin error visible.
      for (final col in [
        '${EntradasRepeccionTable.columnManejaTemperatura} INTEGER',
        '${EntradasRepeccionTable.columnTemperatura} REAL',
        '${EntradasRepeccionTable.columnType} TEXT',
        '${EntradasRepeccionTable.columnPropietario} TEXT',
        '${EntradasRepeccionTable.columnManejoPropietario} INTEGER DEFAULT 0',
        '${EntradasRepeccionTable.columnCreateBackorder} TEXT',
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${EntradasRepeccionTable.tableName} ADD COLUMN $col',
          );
        } catch (e) {
          debugPrint(
            "Error actualizando a v59 (tbl_entradas_recepcion.$col): $e",
          );
        }
      }
    }

    if (oldVersion < 60) {
      // Validación offline de expedición: sync_pending marca paquetes/productos
      // sueltos validados sin conexión que aún no se enviaron al backend
      // (send_out pendiente). El coordinator los reintenta hasta dejarlos en 0.
      for (final table in [
        ExpedicionPaquetesTable.tableName,
        ExpedicionItemsSueltosTable.tableName,
      ]) {
        try {
          await db.execute(
            'ALTER TABLE $table ADD COLUMN sync_pending INTEGER DEFAULT 0',
          );
        } catch (e) {
          debugPrint("Error actualizando a v60 ($table.sync_pending): $e");
        }
      }
    }

    if (oldVersion < 61) {
      // Listado de sesiones de recepción multiusuario (GET /api/receipt/sessions).
      try {
        await db.execute(RecepcionSessionsTable.createTable());
      } catch (e) {
        debugPrint("Error actualizando a v61 (tbl_recepcion_sessions): $e");
      }
    }

    if (oldVersion < 62) {
      // Pool de productos libres por sesión de recepción multiusuario
      // (POST /api/receipt/session/{id}/pool).
      try {
        await db.execute(RecepcionSessionPoolTable.createTable());
      } catch (e) {
        debugPrint("Error actualizando a v62 (tbl_recepcion_session_pool): $e");
      }
    }

    if (oldVersion < 63) {
      // /api/receipt/sessions ahora manda mucha más info por sesión
      // (proveedor, warehouse_name, numero_lineas, backorder, propietario,
      // etc). Un ALTER por columna: si el dispositivo vino de <61 la tabla
      // ya se creó completa arriba y estas fallan en silencio (columna ya
      // existe), lo esperado.
      for (final statement
          in RecepcionSessionsTable.extraColumnsAlterStatements) {
        try {
          await db.execute(statement);
        } catch (e) {
          debugPrint("Error actualizando a v63 ($statement): $e");
        }
      }
    }

    if (oldVersion < 64) {
      // /api/receipt/session/{id}/pool ahora manda el historial de
      // asignaciones por producto (observaciones[]) — se usa en el tab
      // "Terminados". Mismo patrón que v63: ALTER por columna, falla en
      // silencio si la tabla ya se creó completa arriba.
      for (final statement
          in RecepcionSessionPoolTable.extraColumnsAlterStatements) {
        try {
          await db.execute(statement);
        } catch (e) {
          debugPrint("Error actualizando a v64 ($statement): $e");
        }
      }
    }

    if (oldVersion < 65) {
      // Listado de sesiones de transferencia multiusuario
      // (POST /api/transfer/sessions).
      try {
        await db.execute(TransferenciaSessionsTable.createTable());
      } catch (e) {
        debugPrint("Error actualizando a v65 (tbl_transferencia_sessions): $e");
      }
    }

    if (oldVersion < 66) {
      // /api/configurations: permisos access_stock_info_* por módulo.
      for (final col in ConfigurationsTable.stockInfoColumns) {
        try {
          await db.execute(
            'ALTER TABLE ${ConfigurationsTable.tableName} ADD COLUMN $col INTEGER',
          );
        } catch (e) {
          debugPrint("Error actualizando a v66 ($col): $e");
        }
      }
    }

    if (oldVersion < 67) {
      // Pick Cluster: zonas de trabajo del batch (zonas_trabajo) y fase
      // pendiente (pending_phase) de /api/cluster/picking_batchs.
      try {
        await db.execute(_createZonasTrabajoSql);
      } catch (e) {
        debugPrint("Error actualizando a v67 (tblbatch_zonas_trabajo): $e");
      }
      try {
        await db.execute(
          'ALTER TABLE ${BatchPickingTable.tableName} ADD COLUMN ${BatchPickingTable.columnPendingPhase} TEXT',
        );
      } catch (e) {
        debugPrint("Error actualizando a v67 (pending_phase): $e");
      }
    }

    if (oldVersion < 68) {
      // Los índices nunca se habían creado (ver crearIndices). Va al final:
      // las tablas creadas en migraciones anteriores también los reciben.
      await crearIndices(db, limpiarDuplicados: true);
    }

    if (oldVersion < 69) {
      // Índices de las consultas acotadas del catálogo (barcode y code sin
      // distinguir mayúsculas, category y barcode alterno). IF NOT EXISTS:
      // los existentes no se tocan.
      await crearIndices(db);
    }

    if (oldVersion < 70) {
      // Índice por documento de tbl_terceros: contacto y propietario de
      // Devoluciones se consultan en SQLite (322 mil filas) en vez de
      // cargarse completos en memoria.
      await crearIndices(db);
    }

    if (oldVersion < 71) {
      // Índices de las consultas acotadas de ubicaciones (barcode sin
      // distinguir mayúsculas y almacén). IF NOT EXISTS.
      await crearIndices(db);
    }

    if (oldVersion < 72) {
      // /api/configurations: allow_validate_receipt_multi.
      try {
        await db.execute(
          'ALTER TABLE ${ConfigurationsTable.tableName} ADD COLUMN ${ConfigurationsTable.columnAllowValidateReceiptMulti} INTEGER',
        );
      } catch (e) {
        debugPrint("Error actualizando a v72 (tblconfigurations): $e");
      }
    }

    if (oldVersion < 73) {
      // /api/receipt/sessions: validador asignado, para mostrarlo en la lista.
      for (final col in RecepcionSessionsTable.validatorColumnsDdl) {
        try {
          await db.execute(
            'ALTER TABLE ${RecepcionSessionsTable.tableName} ADD COLUMN $col',
          );
        } catch (e) {
          debugPrint("Error actualizando a v73 ($col): $e");
        }
      }
    }

    if (oldVersion < 74) {
      // /api/receipt/sessions: resto de los campos del validador
      // (picking_validator_id, lines_assigned, current_user_*,
      // can_validate_document).
      for (final col in RecepcionSessionsTable.validatorFlagsColumnsDdl) {
        try {
          await db.execute(
            'ALTER TABLE ${RecepcionSessionsTable.tableName} ADD COLUMN $col',
          );
        } catch (e) {
          debugPrint("Error actualizando a v74 ($col): $e");
        }
      }
    }

    if (oldVersion < 75) {
      // Agregar campos secuencia_wms y placa_wms en tabla de picking
      try {
        await db.execute(
          'ALTER TABLE ${PickingPickTable.tableName} ADD COLUMN ${PickingPickTable.columnSecuenciaWms} TEXT',
        );
      } catch (e) {
        debugPrint("Error actualizando a v75 (columnSecuenciaWms): $e");
      }
      try {
        await db.execute(
          'ALTER TABLE ${PickingPickTable.tableName} ADD COLUMN ${PickingPickTable.columnPlacaWms} TEXT',
        );
      } catch (e) {
        debugPrint("Error actualizando a v75 (columnPlacaWms): $e");
      }
    }

    if (oldVersion < 76) {
      // Agregar campos secuencia_wms y placa_wms en tabla de batch picking
      try {
        await db.execute(
          'ALTER TABLE ${BatchPickingTable.tableName} ADD COLUMN ${BatchPickingTable.columnSecuenciaWms} TEXT',
        );
      } catch (e) {
        debugPrint("Error actualizando a v76 (columnSecuenciaWms): $e");
      }
      try {
        await db.execute(
          'ALTER TABLE ${BatchPickingTable.tableName} ADD COLUMN ${BatchPickingTable.columnPlacaWms} TEXT',
        );
      } catch (e) {
        debugPrint("Error actualizando a v76 (columnPlacaWms): $e");
      }
    }

    if (oldVersion < 77) {
      // Crear tabla de origins de batch para guardar secuencia_wms y placa_wms
      try {
        await db.execute(BatchOriginTable.createTable());
        debugPrint("✓ Tabla BatchOriginTable creada en v77");
      } catch (e) {
        debugPrint("Error actualizando a v77 (BatchOriginTable): $e");
      }
    }

    if (oldVersion < 78) {
      // FORCE: Agregar columnas secuencia_wms y placa_wms a tabla tbldoc_origin
      // Estas columnas son necesarias para persistir datos de origins
      debugPrint("⚙️ Ejecutando migración v78: Agregando columnas a tbldoc_origin");

      try {
        await db.execute(
          'ALTER TABLE tbldoc_origin ADD COLUMN secuencia_wms TEXT',
        );
        debugPrint("✓ Columna secuencia_wms agregada a tbldoc_origin");
      } catch (e) {
        debugPrint("⚠️ Error agregando secuencia_wms: $e");
      }

      try {
        await db.execute(
          'ALTER TABLE tbldoc_origin ADD COLUMN placa_wms TEXT',
        );
        debugPrint("✓ Columna placa_wms agregada a tbldoc_origin");
      } catch (e) {
        debugPrint("⚠️ Error agregando placa_wms: $e");
      }
    }

    if (oldVersion < 79) {
      // secuencia_wms y placa_wms por pedido en tblbatch_pedidos_validate
      for (final col in ['secuencia_wms', 'placa_wms']) {
        try {
          await db.execute(
            'ALTER TABLE tblbatch_pedidos_validate ADD COLUMN $col TEXT',
          );
        } catch (e) {
          debugPrint("Error actualizando a v79 ($col): $e");
        }
      }
    }

    if (oldVersion < 80) {
      // PK (id, type) en tblbatchs y type en el UNIQUE de tblbatch_products:
      // picking y cluster comparten ids de batch y se pisaban el caché.
      try {
        await _rebuildTable(
          db,
          BatchPickingTable.tableName,
          BatchPickingTable.createTable(
              name: '${BatchPickingTable.tableName}_new'),
        );
        await _rebuildTable(db, 'tblbatch_products',
            _createBatchProductsSql('tblbatch_products_new'));
      } catch (e) {
        debugPrint("Error actualizando a v80 (tblbatchs/tblbatch_products): $e");
      }
    }

    if (oldVersion < 81) {
      // consolidado_wms por pedido en los origins de batch (picking y packing)
      try {
        await db.execute(
          'ALTER TABLE tbldoc_origin ADD COLUMN consolidado_wms TEXT',
        );
      } catch (e) {
        debugPrint("Error actualizando a v81 (consolidado_wms): $e");
      }
    }

    if (oldVersion < 82) {
      // Encabezados WMS en expediciones. secuencia/placa se agregaron al
      // CREATE TABLE sin migración: si ya existen el ALTER falla y se ignora.
      for (final col in ['secuencia_wms', 'placa_wms', 'consolidado_wms']) {
        try {
          await db.execute(
            'ALTER TABLE ${ExpedicionPedidosTable.tableName} ADD COLUMN $col TEXT',
          );
        } catch (e) {
          debugPrint("Error actualizando a v82 (expedicion $col): $e");
        }
      }
    }

    if (oldVersion < 83) {
      // consolidado_wms en batch (picking/cluster) y por pedido en cluster
      for (final table in [
        BatchPickingTable.tableName,
        'tblbatch_pedidos_validate',
      ]) {
        try {
          await db.execute(
            'ALTER TABLE $table ADD COLUMN consolidado_wms TEXT',
          );
        } catch (e) {
          debugPrint("Error actualizando a v83 ($table): $e");
        }
      }
    }

    if (oldVersion < 84) {
      // La prioridad de la recepción por batch no se guardaba
      try {
        await db.execute(
          'ALTER TABLE ${EntradaBatchTable.tableName} '
          'ADD COLUMN ${EntradaBatchTable.columnPriority} TEXT',
        );
      } catch (e) {
        debugPrint("Error actualizando a v84 (prioridad batch): $e");
      }
    }

    if (oldVersion < 85) {
      // /api/configurations: maneja_{tipo,peso}_empaque_packing
      for (final col in [
        ConfigurationsTable.columnManejaTipoEmpaquePacking,
        ConfigurationsTable.columnManejaPesoEmpaquePacking,
      ]) {
        try {
          await db.execute(
            'ALTER TABLE ${ConfigurationsTable.tableName} ADD COLUMN $col INTEGER',
          );
        } catch (e) {
          debugPrint("Error actualizando a v85 ($col): $e");
        }
      }
    }
  }

  //todo repositorios de las tablas
  // Método para obtener una instancia del repositorio de novedades
  NovedadesRepository get novedadesRepository => NovedadesRepository();
  // Método para obtener una instancia del repositorio de batchs
  BatchPickingRepository get batchPickingRepository => BatchPickingRepository();
  // Método para obtener una instancia del repositorio de submuelles
  SubmuellesRepository get submuellesRepository => SubmuellesRepository();
  //metodo  para obtener una instancia del repositorio de URLs recientes
  UrlsRecientesRepository get urlsRecientesRepository =>
      UrlsRecientesRepository();
  //metodo  para obtener una instancia del repositorio de configuraciones
  ConfigurationsRepository get configurationsRepository =>
      ConfigurationsRepository();
  //metodo  para obtener una instancia del repositorio de pedidos packing
  PedidosPackingRepository get pedidosPackingRepository =>
      PedidosPackingRepository();
  //metodo  para obtener una instancia del repositorio de paquetes
  PackagesRepository get packagesRepository => PackagesRepository();
  //metodo  para obtener una instancia del repositorio de barcodes
  BarcodesRepository get barcodesPackagesRepository => BarcodesRepository();
  //metodo  para obtener una instancia del repositorio de productos de un pedido
  ProductosPedidosRepository get productosPedidosRepository =>
      ProductosPedidosRepository();
  //metodo  para obtener una instancia del repositorio de batchs para packing
  BatchPackingRepository get batchPackingRepository => BatchPackingRepository();
  //metodo  para obtener una instancia del repositorio de productos de entradas de recepcion
  ProductsEntradaRepository get productEntradaRepository =>
      ProductsEntradaRepository();
  //metodo  para obtener una instancia del repositorio  de entradas de recepcion
  EntradasRepository get entradasRepository => EntradasRepository();
  //metodo  para obtener una instancia del repositorio  de transferencias
  TransferenciaRepository get transferenciaRepository =>
      TransferenciaRepository();
  //metodo  para obtener una instancia del repositorio  de prodcutos de una transferencia
  ProductTransferenciaRepository get productTransferenciaRepository =>
      ProductTransferenciaRepository();
  //metodo  para obtener una instancia del repositorio  de ubicaciones
  UbicacionesRepository get ubicacionesRepository => UbicacionesRepository();

  //metodo  para obtener una instancia del repositorio  de barcodes de inventario
  BarcodesInventarioRepository get barcodesInventarioRepository =>
      BarcodesInventarioRepository();

  //metodo  para obtener una instancia del repositorio  de productos de inventario
  ProductInventarioRepository get productoInventarioRepository =>
      ProductInventarioRepository();

  WarehouseRepository get warehouseRepository => WarehouseRepository();

  DocOriginRepository get docOriginRepository => DocOriginRepository();

  //metodo  para obtener una instancia del repositorio  de picking por pick
  PickingPickRepository get pickRepository => PickingPickRepository();

  PickProductsRepository get pickProductsRepository => PickProductsRepository();
  //metodo para obtener una instancia del repositorio de entrada por batch
  EntradaBatchRepository get entradaBatchRepository => EntradaBatchRepository();
  //metodo pra obtener una instancia del repositorio de productos de recepcion por batch
  ProductsEntradaBatchRepository get productsEntradaBatchRepository =>
      ProductsEntradaBatchRepository();

  //metodo para onteer una instancia del repositorio de packig por pedido
  PedidoPackRepository get pedidoPackRepository =>
      PedidoPackRepository(_instance);

  ProductDevolucionRepository get devolucionRepository =>
      ProductDevolucionRepository(_instance);

  TercerosRepository get tercerosRepository => TercerosRepository();

  OrdenConteoRepository get ordenRepository => OrdenConteoRepository();

  ProductoOrdenConteoRepository get productoOrdenConteoRepository =>
      ProductoOrdenConteoRepository();

  UbicacionesConteoRepository get ubicacionesConteoRepository =>
      UbicacionesConteoRepository();

  CategoriasConteoRepository get categoriasConteoRepository =>
      CategoriasConteoRepository();

  ProductosConteoRepository get productosConteoRepository =>
      ProductosConteoRepository();

  //repositorio de productos para crear transferencia
  ProductCreateTransferRepository get productCreateTransferRepository =>
      ProductCreateTransferRepository();

  //repositorio de pedidos de packing consolidade
  PedidosPackingConsolidateRepository get pedidosPackingConsolidateRepository =>
      PedidosPackingConsolidateRepository();

  //repositorio de batchs de packing consolidade
  BatchPackingConsolidateRepository get batchPackingConsolidateRepository =>
      BatchPackingConsolidateRepository();

  //repositorios del módulo de expedición
  ExpedicionPedidosRepository get expedicionPedidosRepository =>
      ExpedicionPedidosRepository();

  ExpedicionPaquetesRepository get expedicionPaquetesRepository =>
      ExpedicionPaquetesRepository();

  ExpedicionItemsRepository get expedicionItemsRepository =>
      ExpedicionItemsRepository();

  ExpedicionItemsSueltosRepository get expedicionItemsSueltosRepository =>
      ExpedicionItemsSueltosRepository();

  //repositorios del módulo de recepción multiusuario
  RecepcionSessionsRepository get recepcionSessionsRepository =>
      RecepcionSessionsRepository();

  RecepcionSessionPoolRepository get recepcionSessionPoolRepository =>
      RecepcionSessionPoolRepository();

  //repositorios del módulo de transferencia multiusuario
  TransferenciaSessionsRepository get transferenciaSessionsRepository =>
      TransferenciaSessionsRepository();

  Future<Database> getDatabaseInstance() async {
    if (_database != null) {
      await _ensureExpeditionSyncColumns(_database!);
      return _database!; // Si la base de datos ya está abierta, retornarla
    }
    _database = await initDB(); // Intenta abrir la base de datos
    await _ensureExpeditionSyncColumns(_database!);
    return _database!;
  }

  // Se ejecuta una sola vez por proceso.
  static bool _syncColumnsEnsured = false;

  /// Garantiza que las columnas sync_pending existan en las tablas de
  /// expedición aunque la migración v60 no haya corrido (por ejemplo tras un
  /// hot reload con la BD ya abierta en la versión anterior). Es idempotente:
  /// si la columna ya existe, el ALTER falla con "duplicate column" y se ignora.
  Future<void> _ensureExpeditionSyncColumns(Database db) async {
    if (_syncColumnsEnsured) return;
    _syncColumnsEnsured = true;
    for (final table in [
      ExpedicionPaquetesTable.tableName,
      ExpedicionItemsSueltosTable.tableName,
    ]) {
      try {
        await db.execute(
          'ALTER TABLE $table ADD COLUMN sync_pending INTEGER DEFAULT 0',
        );
      } catch (_) {
        // La columna ya existe (caso normal): nada que hacer.
      }
    }
  }

  //Todo: Métodos para batchs_products

  Future<void> insertBatchProducts(
    List<ProductsBatch> productsBatchList,
    String type,
  ) async {
    try {
      final db = await getDatabaseInstance();
      if (db == null) return;

      await db.transaction((txn) async {
        final batch = txn.batch();

        // Obtener todos los registros existentes una sola vez
        final existing = await txn.query(
          'tblbatch_products',
          columns: ['id_product', 'batch_id', 'id_move'],
          where: 'type = ?',
          whereArgs: [type],
        );
        final existingSet = existing
            .map((e) => '${e['id_product']}_${e['batch_id']}_${e['id_move']}')
            .toSet();

        for (var product in productsBatchList) {
          final key =
              '${product.idProduct}_${product.batchId}_${product.idMove}';

          final data = {
            "id": product.id,
            "id_product": product.idProduct,
            "type": type,
            "batch_id": product.batchId,
            "expire_date": product.expireDate == false
                ? ""
                : product.expireDate,
            "pedido": product.pedido,
            "pedido_id": product.pedidoId,
            "product_id": product.productId?[1],
            "location_id": product.locationId?[1],
            "lot_id": product.lotId == "" ? "" : product.lotId?[1],
            "rimoval_priority": product.rimovalPriority,
            'product_tracking': product.productTracking,
            "barcode_location_dest": product.barcodeLocationDest == false
                ? ""
                : product.barcodeLocationDest,
            "barcode_location": product.barcodeLocation == false
                ? ""
                : product.barcodeLocation,
            "lote_id": product.loteId,
            "id_move": product.idMove,
            "location_dest_id": product.locationDestId?[1],
            "id_location_dest": product.locationDestId?[0],
            "quantity": product.quantity,
            "unidades": product.unidades,
            "muelle_id": product.locationDestId?[0],
            "barcode": product.barcode == false ? "" : product.barcode,
            "weight": product.weigth,
            "origin": product.origin,
            "is_separate": product.isSeparate.toString(),
            //si el producto esta separado en la hora de insertarlo quiere decir que ya esta en el wms (odoo)
            "is_send_odoo": product.isSeparate == 0 ? null : product.isSeparate,
            "time_separate": _parseDurationToSeconds(product.timeSeparate),

            "observation": product.observation == false
                ? ""
                : product.observation,
            "quantity_separate": product.quantitySeparate,
            'fecha_transaccion': product.fechaTransaccion == false
                ? ""
                : product.fechaTransaccion,
          };

          if (existingSet.contains(key)) {
            // Actualizar si ya existe
            batch.update(
              'tblbatch_products',
              data,
              where:
                  'id_product = ? AND batch_id = ? AND id_move = ? AND type = ?',
              whereArgs: [
                product.idProduct,
                product.batchId,
                product.idMove,
                type,
              ],
            );
          } else {
            // Insertar si no existe
            batch.insert(
              'tblbatch_products',
              data,
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }

        await batch.commit(noResult: true); // Mejor rendimiento
      });
    } catch (e, s) {
      debugPrint('Error insertBatchProducts: $e => $s');
    }
  }

  Future<int> getProductCount() async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM ${ProductInventarioTable.tableName}',
      );
      return result.isNotEmpty ? (result.first['count'] as int? ?? 0) : 0;
    } catch (e) {
      debugPrint("Error al contar productos de SQLite: $e");
      return 0;
    }
  }

  // `type` en el UNIQUE: el mismo batch de Odoo puede estar cacheado a la vez
  // como 'batch' y como 'cluster' sin que uno pise el avance del otro.
  static String _createBatchProductsSql(String name) => '''
      CREATE TABLE $name (
        row_id INTEGER PRIMARY KEY AUTOINCREMENT,
        id INTEGER,
        type TEXT,
        pedido TEXT,
        pedido_id INTEGER,
        id_product INTEGER,
        batch_id INTEGER,
        expire_date VARCHAR(255),
        product_id INTEGER,
        picking_id TEXT,
        lot_id TEXT,
        lote_id INTEGER,
        id_move INTEGER,
        location_id TEXT,
        location_dest_id TEXT,
        id_location_dest INTEGER,
        quantity INTEGER,
        barcode TEXT,
        rimoval_priority INTEGER,
        barcode_location_dest TEXT,
        barcode_location TEXT,
        quantity_separate INTEGER,
        is_selected INTEGER,
        is_separate INTEGER,
        is_pending INTEGER,
        order_product INTEGER,
        time_separate DECIMAL(10,2),
        time_separate_start VARCHAR(255),
        time_separate_end VARCHAR(255),
        origin VARCHAR(255),
        observation TEXT,
        unidades TEXT,
        weight INTEGER,
        is_muelle INTEGER,
        muelle_id INTEGER,
        is_location_is_ok INTEGER,
        product_tracking TEXT,
        product_is_ok INTEGER,
        is_quantity_is_ok INTEGER,
        location_dest_is_ok INTEGER,
        fecha_transaccion VARCHAR(255),
        is_send_odoo INTEGER,
        is_send_odoo_date VARCHAR(255),
        UNIQUE(id_product, batch_id, id_move, type),
        FOREIGN KEY (batch_id) REFERENCES tblbatchs (id)
      )
    ''';

  /// Recrea [table] con el esquema de [createSql] (que debe crear
  /// `${table}_new`) copiando las columnas en común. Mismo orden que recomienda
  /// SQLite (crear nueva → copiar → drop → rename) para no romper las FK de
  /// las tablas hijas.
  Future<void> _rebuildTable(
      Database db, String table, String createSql) async {
    final tmp = '${table}_new';
    // Savepoint: si algo falla a mitad, la tabla original queda intacta.
    await db.execute('SAVEPOINT rebuild_$table');
    try {
      await db.execute('DROP TABLE IF EXISTS $tmp');
      await db.execute(createSql);
      final oldCols = (await db.rawQuery('PRAGMA table_info($table)'))
          .map((c) => c['name'] as String)
          .toSet();
      final cols = (await db.rawQuery('PRAGMA table_info($tmp)'))
          .map((c) => c['name'] as String)
          .where((c) => c != 'row_id' && oldCols.contains(c))
          .join(', ');
      await db.execute(
          'INSERT OR IGNORE INTO $tmp ($cols) SELECT $cols FROM $table');
      await db.execute('DROP TABLE $table');
      await db.execute('ALTER TABLE $tmp RENAME TO $table');
      await db.execute('RELEASE rebuild_$table');
    } catch (_) {
      await db.execute('ROLLBACK TO rebuild_$table');
      await db.execute('RELEASE rebuild_$table');
      rethrow;
    }
  }

  static const String _createZonasTrabajoSql = '''
    CREATE TABLE IF NOT EXISTS tblbatch_zonas_trabajo (
      id INTEGER,
      batch_id INTEGER,
      zone_id INTEGER,
      name TEXT,
      estado TEXT,
      user_id INTEGER,
      user_name TEXT,
      UNIQUE(batch_id, zone_id),
      FOREIGN KEY (batch_id) REFERENCES tblbatchs (id)
    )
  ''';

  Future<void> insertZonasTrabajo(List<ZonaTrabajoModel> zonas) async {
    try {
      final db = await getDatabaseInstance();
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (var z in zonas) {
          batch.insert(
            'tblbatch_zonas_trabajo',
            {
              "id": z.id,
              "batch_id": z.batchId,
              "zone_id": z.zoneId,
              "name": z.name,
              "estado": z.estado,
              "user_id": z.userId,
              "user_name": z.userName,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });
    } catch (e) {
      debugPrint('Error insertZonasTrabajo: $e');
    }
  }

  /// Reemplaza todas las zonas de un batch (p. ej. tras asignarlas al usuario).
  Future<void> replaceZonasTrabajo(
      int batchId, List<ZonaTrabajoModel> zonas) async {
    try {
      final db = await getDatabaseInstance();
      await db.delete(
        'tblbatch_zonas_trabajo',
        where: 'batch_id = ?',
        whereArgs: [batchId],
      );
      await insertZonasTrabajo(zonas);
    } catch (e) {
      debugPrint('Error replaceZonasTrabajo: $e');
    }
  }

  Future<List<ZonaTrabajoModel>> getZonasTrabajo(int batchId) async {
    try {
      final db = await getDatabaseInstance();
      final List<Map<String, dynamic>> maps = await db.query(
        'tblbatch_zonas_trabajo',
        where: 'batch_id = ?',
        whereArgs: [batchId],
      );
      return maps.map((m) => ZonaTrabajoModel.fromJson(m)).toList();
    } catch (e) {
      debugPrint('Error getZonasTrabajo: $e');
      return [];
    }
  }

  Future<void> insertPedidosValidate(List<PedidoValidateModel> pedidos) async {
    try {
      final db = await getDatabaseInstance();
      await db.transaction((txn) async {
        final batch = txn.batch();
        for (var p in pedidos) {
          batch.insert(
            'tblbatch_pedidos_validate',
            {
              "batch_id": p.batchId,
              "name_pedido": p.namePedido,
              "id_picking": p.idPicking,
              "id_pedido": p.idPedido,
              "muelle": p.muelle,
              "id_muelle": p.idMuelle,
              "barcode_muelle": p.barcodeMuelle,
              "is_validated": p.isValidated == true ? 1 : 0,
              "secuencia_wms": p.secuenciaWms,
              "placa_wms": p.placaWms,
              "consolidado_wms": p.consolidadoWms,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        await batch.commit(noResult: true);
      });
    } catch (e) {
      debugPrint('Error insertPedidosValidate: $e');
    }
  }

  Future<List<PedidoValidateModel>> getPedidosValidate(int batchId) async {
    try {
      final db = await getDatabaseInstance();
      final List<Map<String, dynamic>> maps = await db.query(
        'tblbatch_pedidos_validate',
        where: 'batch_id = ?',
        whereArgs: [batchId],
      );
      return maps.map((m) => PedidoValidateModel.fromJson(m)).toList();
    } catch (e) {
      debugPrint('Error getPedidosValidate: $e');
      return [];
    }
  }

  Future<int> getNovedadesCount() async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM ${NovedadesTable.tableName}',
      );
      return result.isNotEmpty ? (result.first['count'] as int? ?? 0) : 0;
    } catch (e) {
      debugPrint("Error al contar novedades de SQLite: $e");
      return 0;
    }
  }

  Future<int> getWarehousesCount() async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM tbl_warehouses',
      );
      return result.isNotEmpty ? (result.first['count'] as int? ?? 0) : 0;
    } catch (e) {
      debugPrint("Error al contar almacenes de SQLite: $e");
      return 0;
    }
  }

  Future<int?> setFieldTableBatchPedidoValidate(
    int batchId,
    String namePedido,
    String field,
    dynamic setValue,
  ) async {
    final db = await getDatabaseInstance();

    final resUpdate = await db.update(
      'tblbatch_pedidos_validate',
      {field: setValue},
      where: 'batch_id = ? AND name_pedido = ?',
      whereArgs: [batchId, namePedido],
    );

    debugPrint("update tblbatch_pedidos_validate ($field): $resUpdate");

    return resUpdate;
  }

  double? _parseDurationToSeconds(dynamic time) {
    try {
      if (time is String && time.contains(':')) {
        final parts = time.split(':').map(int.parse).toList();
        if (parts.length == 3) {
          final duration = Duration(
            hours: parts[0],
            minutes: parts[1],
            seconds: parts[2],
          );
          return duration.inSeconds.toDouble();
        }
      }
    } catch (e) {
      debugPrint('Error parsing time_separate: $e');
    }
    return null; // Si no es válido, devuelve null
  }

  //metodo para traer un producto de un batch de la tabla tblbatch_products
  Future<ProductsBatch?> getProductBatch(
    int batchId,
    int productId,
    int idMove,
    String type,
  ) async {
    final db = await getDatabaseInstance();
    final List<Map<String, dynamic>> maps = await db.query(
      'tblbatch_products',
      where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
      whereArgs: [batchId, productId, idMove, type],
    );

    if (maps.isNotEmpty) {
      return ProductsBatch.fromMap(maps.first);
    }
    return null;
  }

  //* Obtener todos los productos de tblbatch_products
  Future<List<ProductsBatch>> getProducts(String type) async {
    final db = await getDatabaseInstance();
    final List<Map<String, dynamic>> maps = await db.query(
      'tblbatch_products',
      where: 'type = ?',
      whereArgs: [type],
    );
    return maps.map((map) => ProductsBatch.fromMap(map)).toList();
  }

  //* Obtener un batch con sus productos
  Future<BatchWithProducts?> getBatchWithProducts(
    int batchId,
    String type,
  ) async {
    try {
      final db = await getDatabaseInstance();
      final List<Map<String, dynamic>> batchMaps = await db.query(
        'tblbatchs',
        where: 'id = ? AND type = ?',
        whereArgs: [batchId, type],
      );
      if (batchMaps.isEmpty) {
        return null; // No se encontró el batch
      }

      final BatchsModel batch = BatchsModel.fromMap(batchMaps.first);
      final List<Map<String, dynamic>> productMaps = await db.query(
        'tblbatch_products',
        where: 'batch_id = ? AND type = ?',
        whereArgs: [batchId, type],
      );
      final List<ProductsBatch> products = productMaps
          .map((map) => ProductsBatch.fromMap(map))
          .toList();

      return BatchWithProducts(batch: batch, products: products);
    } catch (e, s) {
      debugPrint('Error getBatchWithProducts: $e => $s');
    }
    return null;
  }
  //* Obtener un batch con sus productos

  //Todo: Eliminar todos los registros

  //metodo para eliminar lo de conteo
  Future<void> deleTerceros() async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      await db.delete(TercerosTable.tableName);
    } catch (e) {
      debugPrint("Error al limpiar tabla tbl_terceros: $e");
    }
  }

  Future<int> getTercerosCount() async {
    try {
      Database db = await DataBaseSqlite().getDatabaseInstance();
      final List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM ${TercerosTable.tableName}',
      );
      return result.isNotEmpty ? (result.first['count'] as int? ?? 0) : 0;
    } catch (e) {
      debugPrint("Error al contar terceros de SQLite: $e");
      return 0;
    }
  }

  Future<void> deleConteo() async {
    final db = await getDatabaseInstance();
    await db.delete(OrdenTable.tableName);
    await db.delete(ProductosOrdenConteoTable.tableName);
    await db.delete(CategoriasConteoTable.tableName);
    await db.delete(UbicacionesConteoTable.tableName);
    await db.delete(ProductosConteoTable.tableName);
    await deleBarcodes("orden");
  }

  Future<void> deleAllPicking() async {
    final db = await getDatabaseInstance();
    await db.delete(BatchPickingTable.tableName);
    await db.delete('tblbatch_products');
    await db.delete('tblbatch_pedidos_validate');
    await db.delete('tblbatch_zonas_trabajo');
    await db.delete(SubmuellesTable.tableName);
    await deleOrigin("picking");
    await deleOrigin("components");
  }

  Future<void> delePicking(String type) async {
    final db = await getDatabaseInstance();
    await db.delete(
      BatchPickingTable.tableName,
      where: '${BatchPickingTable.columnType} = ?',
      whereArgs: [type],
    );
    await db.delete('tblbatch_products', where: 'type = ?', whereArgs: [type]);
    // Pedidos y zonas solo los usa Pick Cluster; borrarlos al refrescar
    // otro tipo de picking dejaba los clusters sin pedidos ni zonas.
    if (type == 'cluster') {
      await db.delete('tblbatch_pedidos_validate');
      await db.delete('tblbatch_zonas_trabajo');
    }
    await deleBarcodes(type);
    await db.delete(SubmuellesTable.tableName);
    await deleOrigin(type);
  }

  Future<void> delePick(String typPick) async {
    final db = await getDatabaseInstance();
    await db.delete(
      PickingPickTable.tableName,
      where: '${PickingPickTable.columnTypePick} = ?',
      whereArgs: [typPick],
    );
    await db.delete(
      PickProductsTable.tableName,
      where: '${PickProductsTable.columnTypePick} = ?',
      whereArgs: [typPick],
    );
    await deleBarcodes(typPick);
  }

  Future<void> deleteAll() async {
    final db = await DataBaseSqlite().getDatabaseInstance();
    await db.delete(UbicacionesTable.tableName);
  }

  Future<int> getUbicacionesCount() async {
    try {
      final db = await DataBaseSqlite().getDatabaseInstance();
      final List<Map<String, dynamic>> result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM ${UbicacionesTable.tableName}',
      );
      return result.isNotEmpty ? (result.first['count'] as int? ?? 0) : 0;
    } catch (e) {
      debugPrint("Error al contar ubicaciones de SQLite: $e");
      return 0;
    }
  }

  Future<void> delePickAll() async {
    final db = await getDatabaseInstance();
    await db.delete(PickingPickTable.tableName);
    await db.delete(PickProductsTable.tableName);
    await deleBarcodes("pick");
    await deleBarcodes("picking");
  }

  Future<void> deleReceptionBatch() async {
    final db = await getDatabaseInstance();
    await db.delete(EntradaBatchTable.tableName);
    await db.delete(ProductRecepcionBatchTable.tableName);
    await deleBarcodes("reception-batch");
  }

  Future<void> delePacking(String type) async {
    final db = await getDatabaseInstance();
    if (type == "packing-batch") {
      await deleOrigin("packing");
      await db.delete(BatchPackingTable.tableName);
    }
    if (type == "packing-pack") {
      await db.delete(PedidoPackTable.tableName);
    }
    if (type == "packing-batch-consolidate-") {
      await db.delete(BatchPackingConsolidateTable.tableName);
      await db.delete(PedidosPackingConsolidateTable.tableName);
    }

    await db.delete(
      PedidosPackingTable.tableName,
      where: '${PedidosPackingTable.columnType} = ?',
      whereArgs: [type],
    );
    await db.delete(
      ProductosPedidosTable.tableName,
      where: '${ProductosPedidosTable.columnType} = ?',
      whereArgs: [type],
    );
    await db.delete(
      PackagesTable.tableName,
      where: '${PackagesTable.columnType} = ?',
      whereArgs: [type],
    );
    await deleBarcodes(type);
  }

  Future<void> delePackingAll() async {
    final db = await getDatabaseInstance();
    await db.delete(BatchPackingTable.tableName);
    await db.delete(PedidosPackingTable.tableName);
    await db.delete(ProductosPedidosTable.tableName);
    await db.delete(PackagesTable.tableName);
    // Packing por pedido (listado de index.dart) vive en tbl_pedido_pack, y el
    // consolidado en sus propias tablas: antes no se borraban aquí, y tras
    // cerrar sesión / entrar con otro cliente el listado seguía mostrando los
    // pedidos del cliente anterior.
    await db.delete(PedidoPackTable.tableName);
    await db.delete(BatchPackingConsolidateTable.tableName);
    await db.delete(PedidosPackingConsolidateTable.tableName);
    await deleBarcodes("packing-batch");
    await deleBarcodes("packing");
    await deleBarcodes("packing-pack");
  }

  Future<void> deleRecepcion(String type) async {
    final db = await getDatabaseInstance();
    await db.delete(
      ProductRecepcionTable.tableName,
      where: '${ProductRecepcionTable.columnType} = ?',
      whereArgs: [type],
    );
    await db.delete(
      EntradasRepeccionTable.tableName,
      where: '${EntradasRepeccionTable.columnType} = ?',
      whereArgs: [type],
    );
    await deleBarcodes("reception");
  }

  Future<void> deleInventario() async {
    final db = await getDatabaseInstance();
    await db.transaction((txn) async {
      await txn.execute(
        'DROP TABLE IF EXISTS ${ProductInventarioTable.tableName}',
      );
      await txn.execute(ProductInventarioTable.createTable());
      for (final sql in ProductInventarioTable.indices) {
        await txn.execute(sql);
      }
      await txn.execute(
        'DROP TABLE IF EXISTS ${BarcodesInventarioTable.tableName}',
      );
      await txn.execute(BarcodesInventarioTable.createTable());
      for (final sql in BarcodesInventarioTable.indices) {
        await txn.execute(sql);
      }
    });
  }

  Future<void> deleTrasnferencia(String type) async {
    final db = await getDatabaseInstance();
    //transferencia
    await db.delete(
      TransferenciaTable.tableName,
      where: '${TransferenciaTable.columnType} = ?',
      whereArgs: [type],
    );
    await db.delete(
      ProductTransferenciaTable.tableName,
      where: '${ProductTransferenciaTable.columnType} = ?',
      whereArgs: [type],
    );
    await deleBarcodes("transfer");
  }

  Future<void> deleAllTrasnferencia() async {
    final db = await getDatabaseInstance();
    //transferencia
    await db.delete(TransferenciaTable.tableName);
    await db.delete(ProductTransferenciaTable.tableName);
    await deleBarcodes("transfer");
  }

  Future<void> deleOthers() async {
    final db = await getDatabaseInstance();
    await db.delete(ConfigurationsTable.tableName);
    await db.delete(NovedadesTable.tableName);
    // Las ubicaciones sobreviven al cierre de sesión (sync incremental, ver
    // getUserLocations); solo 'Eliminar base de datos' las borra.
    await db.delete(WarehouseTable.tableName);
  }

  Future<void> deleBarcodes(String barcodeType) async {
    final db = await getDatabaseInstance();
    //eliminamos los codigos de barras que tienen el mismo tipo
    await db.delete(
      BarcodesPackagesTable.tableName,
      where: '${BarcodesPackagesTable.columnBarcodeType} = ?',
      whereArgs: [barcodeType],
    );
  }

  Future<void> deleOrigin(String originType) async {
    final db = await getDatabaseInstance();
    //eliminamos los codigos de barras que tienen el mismo tipo
    await db.delete(
      DocOriginTable.tableName,
      where: '${DocOriginTable.columnOriginType} = ?',
      whereArgs: [originType],
    );
  }

  Future<void> deleAllBarcodes({bool keepPacking = false}) async {
    final db = await getDatabaseInstance();
    //eliminamos todos los codigos de barras (salvo los de packing si se pide)
    if (keepPacking) {
      await db.delete(
        BarcodesPackagesTable.tableName,
        where: '${BarcodesPackagesTable.columnBarcodeType} NOT LIKE ?',
        whereArgs: ['packing%'],
      );
      return;
    }
    await db.delete(BarcodesPackagesTable.tableName);
  }

  Future<void> deleAllRecepcion() async {
    final db = await getDatabaseInstance();
    await db.delete(ProductRecepcionTable.tableName);
    await db.delete(EntradasRepeccionTable.tableName);
    await deleBarcodes("reception");
  }

  /// Borra las 4 tablas del módulo de expedición. El orden va de hijas a padre
  /// para no dejar filas huérfanas si alguna eliminación falla a medias.
  Future<void> deleExpedicion() async {
    await expedicionItemsRepository.deleteAllItems();
    await expedicionItemsSueltosRepository.deleteAllItemsSueltos();
    await expedicionPaquetesRepository.deleteAllPaquetes();
    await expedicionPedidosRepository.deleteAllExpediciones();
  }

  Future<void> deleRecepcionSessions() async {
    await recepcionSessionsRepository.deleteAllSessions();
  }

  Future<void> deleRecepcionSessionPool(int sessionId) async {
    await recepcionSessionPoolRepository.deleteBySession(sessionId);
  }

  /// Limpia todo lo local de recepción multiusuario (sesiones + pool de
  /// todas las sesiones) — se usa al cerrar sesión de la app, no al salir
  /// de una sesión de recepción puntual. Los claims ("mis asignados") no
  /// se persisten localmente, así que no hay nada que borrar ahí.
  Future<void> deleRecepcionMultiusuario() async {
    await deleRecepcionSessions();
    await recepcionSessionPoolRepository.deleteAll();
  }

  Future<void> deleTransferenciaSessions() async {
    await transferenciaSessionsRepository.deleteAllSessions();
  }

  /// Como [deleExpedicion] pero conserva las expediciones cuyos ids están en
  /// [keepExpeditionIds] (y todos sus hijos). Se usa en el re-fetch para no
  /// borrar expediciones con paquetes/productos validados sin conexión que
  /// todavía están pendientes de enviar al backend. Si el set viene vacío,
  /// equivale a [deleExpedicion] (borra todo).
  Future<void> deleExpedicionExcept(Set<int> keepExpeditionIds) async {
    if (keepExpeditionIds.isEmpty) {
      await deleExpedicion();
      return;
    }

    final db = await getDatabaseInstance();
    final keep = keepExpeditionIds.toList();
    final ph = List.filled(keep.length, '?').join(',');

    await db.delete(
      ExpedicionItemsTable.tableName,
      where: 'expedition_id NOT IN ($ph)',
      whereArgs: keep,
    );
    await db.delete(
      ExpedicionItemsSueltosTable.tableName,
      where: 'expedition_id NOT IN ($ph)',
      whereArgs: keep,
    );
    await db.delete(
      ExpedicionPaquetesTable.tableName,
      where: 'expedition_id NOT IN ($ph)',
      whereArgs: keep,
    );
    await db.delete(
      ExpedicionPedidosTable.tableName,
      where: 'expedition_id NOT IN ($ph)',
      whereArgs: keep,
    );
  }

  /// [keepPacking]: no borra nada de packing (pedidos, productos, paquetes ni
  /// sus barcodes). Se usa en cierres de sesión automáticos (expiración), donde
  /// el operario puede tener productos en estado "Preparado" sin empacar que
  /// no deben perderse; ver `PackingPreservation`.
  /// [borrarCatalogo]: el catálogo de productos (inventario + sus barcodes)
  /// y las ubicaciones sobreviven al cierre de sesión; solo "Eliminar base de
  /// datos" los borra. Si se entra a otra empresa, los reemplazan sus syncs.
  Future<void> deleteBDCloseSession({
    bool keepPacking = false,
    bool borrarCatalogo = false,
  }) async {
    await deleAllPicking();
    await delePickAll();
    if (!keepPacking) await delePackingAll();
    await deleAllRecepcion();
    await deleAllTrasnferencia();
    if (borrarCatalogo) {
      await deleInventario();
      final db = await getDatabaseInstance();
      await db.delete(UbicacionesTable.tableName);
    }
    await deleOthers();
    await deleReceptionBatch();
    await deleAllBarcodes(keepPacking: keepPacking);
    await deleConteo();
    // Terceros son del cliente (empresa): sin esto el siguiente login a OTRO
    // cliente veía el conteo de terceros del anterior en el Resumen operativo
    // y, al ya no precargarse, Devoluciones usaba esos terceros ajenos.
    await deleTerceros();
    await deleExpedicion();
    await deleRecepcionMultiusuario();
    await deleTransferenciaSessions();
    // SQLite quedó vacío: los caches en memoria (singletons de getIt) ya no
    // reflejan nada.
    SessionManager.invalidateMemoryCaches();
  }

  //*metodo para actualizar la tabla de productos de un batch
  Future<int?> setFieldTableBatchProducts(
    int batchId,
    int productId,
    String field,
    dynamic setValue,
    int idMove,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    // ✅ SOLUCIÓN: Usamos '?' para los valores y pasamos una lista de argumentos.
    // Nota: $field se deja igual porque es el nombre de la columna, no un valor.
    final resUpdate = await db.rawUpdate(
      'UPDATE tblbatch_products SET $field = ? WHERE batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
      [setValue, batchId, productId, idMove, type],
    ); // <--- Aquí pasamos la lista

    debugPrint("update tblbatch_products ($field): $resUpdate");

    return resUpdate;
  }

  // ✅ 1. Método genérico para actualizar un campo string
  // Usamos db.update para manejar automáticamente los tipos de datos
  Future<int?> setFieldStringTableBatchProducts(
    int batchId,
    int productId,
    String field,
    dynamic setValue,
    int idMove,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    // db.update es mejor que rawUpdate porque maneja las comillas automáticamente
    return await db.update(
      'tblbatch_products',
      {field: setValue}, // Mapa: columna -> valor
      where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
      whereArgs: [batchId, productId, idMove, type],
    );
  }

  // ✅ 2. Obtener un campo específico
  Future<String> getFieldTableProducts(
    int batchId,
    int productId,
    int moveId,
    String field,
    String type,
  ) async {
    try {
      final db = await getDatabaseInstance();

      final res = await db.query(
        'tblbatch_products',
        columns: [field],
        where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
        whereArgs: [batchId, productId, moveId, type],
        limit: 1,
      );

      if (res.isNotEmpty) {
        return res.first[field].toString();
      }
      return "";
    } catch (e, s) {
      debugPrint("error getFieldTableProducts: $e => $s");
      return "";
    }
  }

  // --- MÉTODOS PARA EL PICKING (Stopwatch y Novedades) ---

  // ✅ 3. Iniciar cronómetro
  Future<int?> startStopwatch(
    int batchId,
    int productId,
    int moveId,
    String date,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    return await db.update(
      'tblbatch_products',
      {'time_separate_start': date},
      where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
      whereArgs: [batchId, productId, moveId, type],
    );
  }

  // ✅ 4. Guardar tiempo total
  Future<int?> totalStopwatchProduct(
    int batchId,
    int productId,
    int moveId,
    double time,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    return await db.update(
      'tblbatch_products',
      {'time_separate': time},
      where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
      whereArgs: [batchId, productId, moveId, type],
    );
  }

  // ✅ 5. Finalizar cronómetro
  Future<int?> endStopwatchProduct(
    int batchId,
    String date,
    int productId,
    int moveId,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    return await db.update(
      'tblbatch_products',
      {'time_separate_end': date},
      where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
      whereArgs: [batchId, productId, moveId, type],
    );
  }

  // ✅ 6. Actualizar fecha transacción
  Future<int?> dateTransaccionProduct(
    int batchId,
    String date,
    int productId,
    int moveId,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    return await db.update(
      'tblbatch_products',
      {'fecha_transaccion': date},
      where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
      whereArgs: [batchId, productId, moveId, type],
    );
  }

  // ✅ 7. Actualizar novedad u observación
  Future<int?> updateNovedad(
    int batchId,
    int productId,
    String novedad,
    int idMove,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    return await db.update(
      'tblbatch_products',
      {'observation': novedad},
      where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
      whereArgs: [batchId, productId, idMove, type],
    );
  }

  // --- MÉTODOS DE INCREMENTO (Estos ya estaban bien, solo retoques) ---

  // ✅ 8. Incrementar cantidad separada en Batch
  Future<int?> incrementProductSeparateQty(int batchId, String type) async {
    final db = await getDatabaseInstance();

    return await db.transaction((txn) async {
      final result = await txn.query(
        'tblbatchs',
        columns: ['product_separate_qty'],
        where: 'id = ? AND type = ?',
        whereArgs: [batchId, type],
      );

      if (result.isNotEmpty) {
        dynamic currentQty = (result.first['product_separate_qty']) ?? 0;
        dynamic newQty = currentQty + 1;

        return await txn.update(
          'tblbatchs',
          {'product_separate_qty': newQty},
          where: 'id = ? AND type = ?',
          whereArgs: [batchId, type],
        );
      }
      return null;
    });
  }

  // ✅ 9. Incrementar cantidad separada en Producto
  Future<int?> incremenQtytProductSeparate(
    int batchId,
    int productId,
    int idMove,
    dynamic quantity,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    return await db.transaction((txn) async {
      final result = await txn.query(
        'tblbatch_products',
        columns: ['quantity_separate', 'quantity'],
        where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
        whereArgs: [batchId, productId, idMove, type],
      );

      if (result.isNotEmpty) {
        // Aseguramos que los números sean tratados como num (int o double)
        num currentQtySeparate =
            (result.first['quantity_separate'] as num?) ?? 0;
        num currentQty = (result.first['quantity'] as num?) ?? 0;

        num newQtySeparate = currentQtySeparate + (quantity as num);

        if (newQtySeparate > currentQty) {
          newQtySeparate = currentQty;
        }

        // CORRECCIÓN: Agregué 'type' al whereArgs del update para ser consistentes
        return await txn.update(
          'tblbatch_products',
          {'quantity_separate': newQtySeparate},
          where: 'batch_id = ? AND id_product = ? AND id_move = ? AND type = ?',
          whereArgs: [batchId, productId, idMove, type],
        );
      }
      return null;
    });
  }

  // --- MÉTODOS DE OBTENCIÓN DE DATOS COMPLETOS ---

  // ✅ 10. Get Producto Batch
  Future<List<Map<String, dynamic>>> getProductBacth(
    int batchId,
    int productId,
    String type,
  ) async {
    final db = await getDatabaseInstance();

    return await db.query(
      'tblbatch_products',
      where: 'batch_id = ? AND id_product = ? AND type = ?',
      whereArgs: [batchId, productId, type],
      limit: 1,
    );
  }

  // ✅ 11. Get Batch
  Future<List<Map<String, dynamic>>> getBacth(int batchId, String type) async {
    final db = await getDatabaseInstance();

    return await db.query(
      'tblbatchs',
      where: 'id = ? AND type = ?',
      whereArgs: [batchId, type],
      limit: 1,
    );
  }
}
