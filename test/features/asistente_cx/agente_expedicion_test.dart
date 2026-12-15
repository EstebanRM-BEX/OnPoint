import 'package:flutter_test/flutter_test.dart';
import 'package:wms_app/features/asistente_cx/data/datasources/agente_expedicion.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_detail.dart';
import 'package:wms_app/features/expedition/domain/entities/expedicion_pedido.dart';
import 'package:wms_app/features/expedition/domain/entities/item_suelto_expedicion.dart';
import 'package:wms_app/features/expedition/domain/entities/paquete_expedicion.dart';

void main() {
  const pedido = ExpedicionPedido(expeditionId: 1, nombre: 'BOD/OUT/001', cliente: 'Nutremax', documentoOrigen: 'S0001');

  test('buscar: exacto por nombre u origen gana; ignora terminadas', () {
    const lista = [
      pedido,
      ExpedicionPedido(expeditionId: 2, nombre: 'BOD/OUT/0011', cliente: 'Nutremax'),
      ExpedicionPedido(expeditionId: 3, nombre: 'BOD/OUT/002', cliente: 'Otro', isTerminated: true),
    ];
    expect(AgenteExpedicion.buscar(lista, 'bod/out/001').map((e) => e.expeditionId), [1]);
    expect(AgenteExpedicion.buscar(lista, 's0001').map((e) => e.expeditionId), [1]);
    expect(AgenteExpedicion.buscar(lista, 'nutrémax').length, 2);
    expect(AgenteExpedicion.buscar(lista, 'BOD/OUT/002'), isEmpty);
  });

  const detail = ExpedicionDetail(
    pedido: pedido,
    paquetes: [
      PaqueteExpedicion(packingId: 10, packageName: 'PACK-001'),
      PaqueteExpedicion(packingId: 11, packageName: 'PACK-002'),
      PaqueteExpedicion(packingId: 12, packageName: 'PACK-003', isValidate: true),
    ],
    itemsSueltos: [ItemSueltoExpedicion(packingId: 20, productName: 'Purina 2kg', productCode: 'P-77')],
  );

  test('seleccion: por nombre o código, solo pendientes, reporta los no hallados', () {
    final s = AgenteExpedicion.seleccion(detail, ['pack-001', 'P-77', 'PACK-003', 'xyz']);
    expect(s.paquetes, [10]);
    expect(s.sueltos, [20]);
    expect(s.sinCoincidir, ['PACK-003', 'xyz']);
    final t = AgenteExpedicion.seleccion(detail, const [], todos: true);
    expect(t.paquetes, [10, 11]);
    expect(t.sueltos, [20]);
  });

  test('planTerminar: con pendientes ofrece backorder; sin listos no se puede', () {
    final p = AgenteExpedicion.planTerminar(detail);
    expect(p.motivo, isNull);
    expect(p.solicitud!.opciones.map((o) => o.id), ['backorder', 'sin_backorder']);

    const completa = ExpedicionDetail(pedido: pedido, paquetes: [PaqueteExpedicion(packingId: 1, isValidate: true)]);
    expect(AgenteExpedicion.planTerminar(completa).solicitud!.opciones.single.id, 'confirmar');

    const nada = ExpedicionDetail(pedido: pedido, paquetes: [PaqueteExpedicion(packingId: 1)]);
    expect(AgenteExpedicion.planTerminar(nada).motivo, contains('Listo'));

    const sinSync = ExpedicionDetail(pedido: pedido, paquetes: [PaqueteExpedicion(packingId: 1, isValidate: true, syncPending: true)]);
    expect(AgenteExpedicion.planTerminar(sinSync).motivo, contains('sin conexión'));
  });

  group('consultar', () {
    const a = ExpedicionPedido(
      expeditionId: 1, nombre: 'OUT/1', cliente: 'Nutremax', responsableId: 7, responsable: 'Ana', secuenciaWms: '2',
      itemsPackValidados: [PaqueteExpedicion(packingId: 1)], itemsPackPendientes: [PaqueteExpedicion(packingId: 2, packageName: 'PACK-2')],
    );
    const b = ExpedicionPedido(expeditionId: 2, nombre: 'OUT/2', cliente: 'Otro', secuenciaWms: '1',
        itemsPackPendientes: [PaqueteExpedicion(packingId: 3)]);
    const c = ExpedicionPedido(expeditionId: 3, nombre: 'OUT/3', cliente: 'Otro', responsableId: 9, responsable: 'Luis',
        itemsValidados: [ItemSueltoExpedicion(packingId: 4)]);
    const lista = [a, b, c];

    test('avance y filtros por responsable, cliente y estado', () {
      expect(AgenteExpedicion.avance(a).porcentaje, 50);
      List<int?> ids(Map<String, dynamic> f) => AgenteExpedicion.filtrar(lista, f, 7).map((e) => e.expeditionId).toList();
      expect(ids({'responsable': 'mias'}), [1]);
      expect(ids({'responsable': 'sin_asignar'}), [2]);
      expect(ids({'responsable': 'usuario', 'usuario': 'luis'}), [3]);
      expect(ids({'cliente': 'otro'}), [2, 3]);
      expect(ids({'estado': 'lista_para_confirmar'}), [3]);
      expect(ids({'estado': 'sin_empezar'}), [2]);
      expect(ids({'orden': 'secuencia'}), [2, 1, 3]);
    });

    test('lista con avance y botones; una sola por texto da el detalle', () {
      final r = AgenteExpedicion.consultar(lista, const {'cliente': 'otro'}, 7);
      expect(r.respuesta['total'], 2);
      expect(r.opciones.first.mensaje, 'Detalle de la expedición OUT/2');
      final d = AgenteExpedicion.consultar(lista, const {'texto': 'OUT/1'}, 7);
      expect(d.ficha!.titulo, 'OUT/1');
      expect(d.ficha!.etiqueta, contains('1/2'));
      expect(d.respuesta['paquetes_pendientes'], ['PACK-2']);
      expect(d.opciones.map((o) => o.titulo), ['Validar pendientes', 'Confirmar expedición', 'Abrir en Expedición']);
    });

    test('paginación de 10 con Ver más', () {
      final muchas = [for (var i = 0; i < 23; i++) ExpedicionPedido(expeditionId: i, nombre: 'OUT/$i')];
      final r = AgenteExpedicion.consultar(muchas, const {}, 7);
      expect(r.opciones.length, 11);
      expect(r.opciones.last.mensaje, contains('página 2'));
      expect(AgenteExpedicion.consultar(muchas, const {'pagina': 3}, 7).opciones.length, 3);
    });
  });
}
