import 'package:wms_app/features/asistente_cx/data/datasources/documentos_operacion.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/lista_documentos.dart';
import 'package:wms_app/features/asistente_cx/domain/entities/opcion_elegible.dart';

/// Pedidos pendientes de un cliente en picking por pedido, packing por pedido
/// o expedición: filtro por cliente, orden y páginas de [porPagina].
class PedidosCliente {
  static const modulos = ['picking_pedido', 'packing_pedido', 'expedicion'];

  static const _camposCliente = ['cliente', 'contacto_name', 'contacto', 'partner_name', 'proveedor'];

  static String _plano(String s) {
    const tildes = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n'};
    final b = StringBuffer();
    for (final c in s.toLowerCase().split('')) {
      b.write(tildes[c] ?? c);
    }
    return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Nombre del cliente del pedido, o null.
  static String? clienteDe(Map d) {
    for (final c in _camposCliente) {
      final t = DocumentosOperacion.texto(d[c]);
      if (t.isNotEmpty) return t;
    }
    return null;
  }

  /// Pedidos cuyo cliente contiene todas las palabras de [cliente] (sin
  /// importar mayúsculas ni tildes). Si coincide con varios clientes, trae
  /// los de todos.
  static List<Map<String, dynamic>> filtrar(List<Map<String, dynamic>> docs, String cliente) {
    final palabras = _plano(cliente).split(' ').where((p) => p.isNotEmpty).toList();
    if (palabras.isEmpty) return const [];
    return docs.where((d) {
      final c = clienteDe(d);
      if (c == null) return false;
      final p = _plano(c);
      return palabras.every(p.contains);
    }).toList();
  }

  /// Respuesta para el agente y la lista para tocar de la página [pagina] (1…).
  static ({Map<String, dynamic> respuesta, List<OpcionElegible> opciones}) pagina(
    String modulo,
    String cliente,
    List<Map<String, dynamic>> docs, {
    int pagina = 1,
  }) {
    final tipo = DocumentosOperacion.tipos[modulo]!;
    final hallados = filtrar(docs, cliente);
    if (hallados.isEmpty) {
      return (
        respuesta: {
          'modulo': tipo.nombre,
          'cliente': cliente,
          'total': 0,
          'total_pendientes_modulo': docs.length,
          'nota': 'No hay pedidos pendientes de ese cliente en ${tipo.nombre} asignables a este usuario. '
              'Los terminados o de otras bodegas no aparecen.',
        },
        opciones: const [],
      );
    }
    final clientes = {for (final d in hallados) clienteDe(d)!}.toList()..sort();
    final r = ListaDocumentos.pagina(
      modulo,
      hallados,
      pagina: pagina,
      mensajeVerMas: (sig) => 'Muestra más pedidos de $cliente en ${tipo.nombre} (página $sig)',
      detalle: (r) => [if (clientes.length > 1) r['tercero'], r['estado'], r['responsable'] ?? 'Sin responsable'],
      extra: {'modulo': tipo.nombre, 'cliente': cliente, 'clientes': clientes},
    );
    final pedidos = r.respuesta.remove('documentos');
    return (respuesta: {...r.respuesta, 'pedidos': pedidos}, opciones: r.opciones);
  }

  /// Botones para elegir el módulo (solo los que el rol puede abrir).
  static List<OpcionElegible> botonesModulo(String cliente, String? rol) => [
        for (final m in modulos)
          if (DocumentosOperacion.bloqueo(DocumentosOperacion.tipos[m]!, rol) == null)
            OpcionElegible(
              titulo: DocumentosOperacion.tipos[m]!.nombre,
              mensaje: 'Pedidos de $cliente en ${DocumentosOperacion.tipos[m]!.nombre}',
              tipo: TipoOpcion.modulo,
            ),
      ];
}
