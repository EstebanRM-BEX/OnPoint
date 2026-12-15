import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/src/presentation/views/wms_picking/models/picking_batch_model.dart';

class PackingOriginsDialog extends StatelessWidget {
  final String batchName;
  final List<Origin> origins;

  const PackingOriginsDialog({
    super.key,
    required this.batchName,
    required this.origins,
  });

  static Future<void> show(
    BuildContext context, {
    required String batchName,
    required List<Origin> origins,
  }) {
    return showDialog(
      context: context,
      builder: (_) => PackingOriginsDialog(
        batchName: batchName,
        origins: origins,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.6,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Documentos de origen - $batchName',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: primaryColorApp,
                  ),
                ),
                const SizedBox(height: 16),
                if (origins.isEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        'No hay documentos de origen',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: origins.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _OriginCard(origin: origins[i]),
                    ),
                  ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColorApp,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Cerrar',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OriginCard extends StatelessWidget {
  final Origin origin;

  const _OriginCard({required this.origin});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pedido: ${origin.name ?? 'Sin nombre'}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 8),
          if (origin.secuenciaWms != null) ...[
            Row(
              children: [
                const Text(
                  'Secuencia: ',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Text(
                  origin.secuenciaWms ?? '-',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
          if (origin.placaWms != null) ...[
            Row(
              children: [
                const Text(
                  'Placa: ',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Text(
                  origin.placaWms ?? '-',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
              ],
            ),
          ],
          if (origin.consolidadoWms != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Text(
                  'Consolidado: ',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Text(
                  origin.consolidadoWms ?? '-',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
