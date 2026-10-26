// batch_origin_table.dart

class BatchOriginTable {
  static const String tableName = 'tblbatch_origins';

  // Columnas de la tabla
  static const String columnId = 'id';
  static const String columnBatchId = 'batch_id';
  static const String columnOriginId = 'origin_id';
  static const String columnOriginName = 'origin_name';
  static const String columnSecuenciaWms = 'secuencia_wms';
  static const String columnPlacaWms = 'placa_wms';

  // Método para crear la tabla
  static String createTable() {
    return '''
      CREATE TABLE $tableName (
        $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
        $columnBatchId INTEGER NOT NULL,
        $columnOriginId INTEGER,
        $columnOriginName TEXT,
        $columnSecuenciaWms TEXT,
        $columnPlacaWms TEXT,
        UNIQUE($columnBatchId, $columnOriginId),
        FOREIGN KEY($columnBatchId) REFERENCES tblbatchs(id) ON DELETE CASCADE
      )
    ''';
  }
}
