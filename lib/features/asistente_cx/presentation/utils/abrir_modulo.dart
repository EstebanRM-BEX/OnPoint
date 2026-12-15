import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wms_app/core/routes/app_router.dart';
import 'package:wms_app/core/utils/apertura_documento.dart';
import 'package:wms_app/shared/utils/app_navigation.dart';
import 'package:wms_app/src/presentation/views/conteo/screens/bloc/conteo_bloc.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/batchs/bloc/recepcion_batch_bloc.dart';
import 'package:wms_app/src/presentation/views/recepcion/modules/individual/screens/bloc/recepcion_bloc.dart';
import 'package:wms_app/src/presentation/views/transferencias/modules/transfer-interna/bloc/transferencia_bloc.dart';

/// Abre un documento desde el chat: prepara el módulo como lo hace el home,
/// va a su lista y deja el pedido en [AperturaDocumento] para que la lista
/// lo abra con su propio flujo.
class AbrirModulo {
  /// Tipo de documento → ruta de su lista.
  static const rutas = <String, String>{
    'recepcion_individual': AppRoutes.listOrdenesCompra,
    'devolucion_individual': AppRoutes.devoluciones,
    'devolucion_batch': AppRoutes.listReceptionBatch,
    'picking_pedido': AppRoutes.pick,
    'picking_batch': AppRoutes.wmsPicking,
    'picking_componentes_pick': AppRoutes.pickingComponentes,
    'picking_componentes_batch': AppRoutes.pickingComponentesBatch,
    'picking_cluster': AppRoutes.pickingCluster,
    'packing_pedido': AppRoutes.packingPedidoV2,
    'packing_batch': AppRoutes.wmsPacking,
    'packing_consolidado': AppRoutes.listPackingConsolidade,
    'transferencia_interna': AppRoutes.transferencias,
    'conteo_fisico': AppRoutes.conteo,
    'expedicion': AppRoutes.listExpedition,
  };

  /// También cierra el chat: goToScreen deja solo la lista en el stack.
  static void abrir(BuildContext context, String tipo, String nombre) {
    final ruta = rutas[tipo];
    if (ruta == null) return;
    switch (tipo) {
      case 'recepcion_individual' || 'devolucion_individual':
        context.read<RecepcionBloc>()
          ..add(GetLocationsDestEvent())
          ..add(LoadAllNovedadesOrderEvent());
      case 'devolucion_batch':
        context.read<RecepcionBatchBloc>()
          ..add(GetLocationsDestReceptionBatchEvent())
          ..add(LoadAllNovedadesReceptionEvent());
      case 'transferencia_interna':
        context.read<TransferenciaBloc>()
          ..add(LoadAllNovedadesTransferEvent())
          ..add(LoadLocations());
      case 'conteo_fisico':
        context.read<ConteoBloc>()
          ..add(GetLocationsConteoEvent())
          ..add(GetConteosFromDBEvent())
          ..add(LoadConfigurationsUserConteo());
    }
    AperturaDocumento.pedir(tipo, nombre);
    goToScreen<void>(context, ruta);
  }
}
