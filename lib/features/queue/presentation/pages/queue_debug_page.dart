import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:wms_app/core/constants/colors.dart';
import 'package:wms_app/core/network/network_info.dart';
import 'package:wms_app/shared/widgets/onpoint_header_surface.dart';
import '../../domain/entities/queue_item_entity.dart';
import '../../domain/repositories/queue_repository_inter.dart';
import '../../data/services/queue_sync_service.dart';

class QueueDebugPage extends StatefulWidget {
  const QueueDebugPage({super.key});

  @override
  State<QueueDebugPage> createState() => _QueueDebugPageState();
}

class _QueueDebugPageState extends State<QueueDebugPage> {
  QueueSyncStatus? _selectedFilter;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          _buildHeader(context),
          Expanded(child: _buildContent()),
        ],
      ),
      floatingActionButton: _buildFAB(context),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return OnPointHeaderSurface(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(
                  Icons.chevron_left,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ),
            Expanded(
              child: Text(
                'Procesamiento',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 44),
          ],
        ),
      ),
    );
  }

  Widget _buildFAB(BuildContext context) {
    return StreamBuilder<List<QueueItemEntity>>(
      stream: GetIt.I<QueueRepositoryInter>().watchAll(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? [];
        final pending = items
            .where((i) => i.status == QueueSyncStatus.incomplete)
            .length;

        return FloatingActionButton.extended(
          onPressed: () => _sendNow(context),
          backgroundColor: Colors.blue,
          foregroundColor: Colors.white,
          elevation: 4,
          icon: const Icon(Icons.cloud_upload),
          label: Text(
            pending == 0 ? 'Enviar ahora' : 'Enviar $pending',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        );
      },
    );
  }

  Widget _buildContent() {
    return StreamBuilder<List<QueueItemEntity>>(
      stream: GetIt.I<QueueRepositoryInter>().watchAll(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final items = snapshot.data ?? [];
        final pending = items
            .where((i) => i.status == QueueSyncStatus.incomplete)
            .length;
        final errors = items
            .where((i) => i.status == QueueSyncStatus.error)
            .length;
        final sent = items
            .where((i) => i.status == QueueSyncStatus.done)
            .length;

        if (items.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_circle_outline,
                    size: 80,
                    color: Colors.green[600],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Todo procesado',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800],
                  ),
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 80),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFilters(pending, errors, sent),
              const SizedBox(height: 20),
              _buildItemsList(items, _selectedFilter),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilters(int pending, int errors, int sent) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _FilterChip(
            label: 'Por revisar',
            count: pending,
            color: Colors.blue,
            isSelected: _selectedFilter == QueueSyncStatus.incomplete,
            onTap: () {
              setState(() {
                _selectedFilter = _selectedFilter == QueueSyncStatus.incomplete
                    ? null
                    : QueueSyncStatus.incomplete;
              });
            },
          ),
          const SizedBox(width: 12),
          _FilterChip(
            label: 'Con error',
            count: errors,
            color: Colors.red,
            isSelected: _selectedFilter == QueueSyncStatus.error,
            onTap: () {
              setState(() {
                _selectedFilter = _selectedFilter == QueueSyncStatus.error
                    ? null
                    : QueueSyncStatus.error;
              });
            },
          ),
          const SizedBox(width: 12),
          _FilterChip(
            label: 'Enviados',
            count: sent,
            color: Colors.green,
            isSelected: _selectedFilter == QueueSyncStatus.done,
            onTap: () {
              setState(() {
                _selectedFilter = _selectedFilter == QueueSyncStatus.done
                    ? null
                    : QueueSyncStatus.done;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildItemsList(List<QueueItemEntity> items, QueueSyncStatus? filter) {
    final filtered = filter == null
        ? items
        : items.where((i) => i.status == filter).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No hay items en esta categoría',
            style: TextStyle(fontSize: 14, color: Colors.grey[600]),
          ),
        ),
      );
    }

    return Column(
      children: filtered.map((item) => _QueueItemCard(item)).toList(),
    );
  }

  Future<void> _sendNow(BuildContext context) async {
    try {
      // Validar conexión ANTES de intentar enviar
      final networkInfo = GetIt.I<NetworkInfo>();
      final hasInternet = await networkInfo.isConnected;

      if (!hasInternet) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Sin conexión a internet - no se puede enviar'),
            duration: Duration(seconds: 3),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final repo = GetIt.I<QueueRepositoryInter>();
      final items = await repo.watchAll().first;

      if (!context.mounted) return;

      if (items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cola vacía - nada que enviar'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      final pending = items
          .where((i) => i.status == QueueSyncStatus.incomplete)
          .length;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Enviando $pending item${pending == 1 ? '' : 's'}...'),
          duration: const Duration(seconds: 2),
          backgroundColor: Colors.blue,
        ),
      );

      try {
        final service = GetIt.I<QueueSyncService>();
        await service.releaseQueue();

        // Esperar un poco para que se actualice el estado
        await Future.delayed(const Duration(milliseconds: 500));

        if (!context.mounted) return;

        // Verificar errores después del envío
        final itemsAfter = await repo.watchAll().first;
        final withErrors = itemsAfter
            .where((i) => i.status == QueueSyncStatus.error)
            .toList();
        final successful = itemsAfter
            .where((i) => i.status == QueueSyncStatus.done)
            .toList();

        if (!context.mounted) return;

        if (withErrors.isNotEmpty) {
          final firstError = withErrors.first.lastError ?? 'Error desconocido';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Error de red',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    firstError,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
              duration: const Duration(seconds: 4),
              backgroundColor: Colors.red[700],
            ),
          );
        } else if (successful.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '✓ ${successful.length} item${successful.length == 1 ? '' : 's'} enviado${successful.length == 1 ? '' : 's'}',
              ),
              duration: const Duration(seconds: 2),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        debugPrint('Error al obtener QueueSyncService: $e');
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.15) : Colors.white,
            border: Border.all(
              color: isSelected ? color : Colors.grey[300]!,
              width: isSelected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? color : Colors.grey[700],
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                count.toString(),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: isSelected ? color : Colors.grey[600],
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QueueItemCard extends StatefulWidget {
  final QueueItemEntity item;

  const _QueueItemCard(this.item);

  @override
  State<_QueueItemCard> createState() => _QueueItemCardState();
}

class _QueueItemCardState extends State<_QueueItemCard> {
  bool _isExpanded = false;
  bool _showRequest = false;
  bool _showError = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final statusColor = _getStatusColor(item.status);
    final statusLabel = _getStatusLabel(item.status);
    final statusIcon = _getStatusIcon(item.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: statusColor, width: 4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => setState(() => _isExpanded = !_isExpanded),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Icon(statusIcon, color: statusColor, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getDisplayName(item),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        if ((item.subtitle ?? '').isNotEmpty) ...[
                          const SizedBox(height: 6),
                          _buildSubtitleWithLines(
                            item.subtitle ?? '',
                            Colors.grey[600]!,
                          ),
                        ],
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: statusColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${item.attempts} intento${item.attempts == 1 ? '' : 's'}',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_isExpanded)
                    IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () => _showDeleteConfirmation(context, item),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Eliminar',
                      color: Colors.red,
                    )
                  else
                    Icon(
                      _isExpanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.grey[400],
                      size: 20,
                    ),
                ],
              ),
              // Detalles expandibles
              if (_isExpanded) ...[
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 12),
                // _buildCompactDetail('ID', item.id),
                _buildCompactDetail('Prioridad', item.priority.name),
                if (item.payload['endpoint'] != null)
                  _buildCopyableDetail(
                    context,
                    'Endpoint',
                    item.payload['endpoint'] as String,
                  ),
                _buildCompactDetail('Creado', _formatDate(item.createdAt)),
                _buildCompactDetail('Actualizado', _formatDate(item.updatedAt)),
                if (item.processedAt != null)
                  _buildCompactDetail(
                    'Procesado',
                    _formatDate(item.processedAt!),
                  ),
                // Request expandible
                if (item.payload['body'] != null) ...[
                  const SizedBox(height: 2),
                  _buildExpandibleSection(
                    'Request',
                    item.payload['body'].toString(),
                    _showRequest,
                    () => setState(() => _showRequest = !_showRequest),
                    primaryColorApp,
                    context,
                  ),
                ],
                // Error expandible
                if (item.lastError != null) ...[
                  const SizedBox(height: 8),
                  _buildExpandibleSection(
                    'Error',
                    _formatErrorMessage(item.lastError!),
                    _showError,
                    () => setState(() => _showError = !_showError),
                    Colors.red,
                    context,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompactDetail(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 85,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 11,
              color: Colors.grey[700],
            ),
          ),
        ),
        Expanded(
          child: SelectableText(
            value,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[600],
              fontFamily: 'monospace',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCopyableDetail(
    BuildContext context,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 85,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 11,
              color: Colors.grey[700],
            ),
          ),
        ),
        Expanded(
          child: SelectableText(
            value,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[600],
              fontFamily: 'monospace',
            ),
          ),
        ),
        GestureDetector(
          onTap: () => _copyToClipboard(context, value, 'Copiado'),
          child: Icon(
            Icons.copy,
            size: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildExpandibleSection(
    String title,
    String content,
    bool isExpanded,
    VoidCallback onTap,
    Color color,
    BuildContext context,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.copy, size: 12),
                        onPressed: () =>
                            _copyToClipboard(context, content, 'Copiado'),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Copiar',
                      ),
                      Icon(
                        isExpanded ? Icons.expand_less : Icons.expand_more,
                        size: 16,
                        color: color,
                      ),
                    ],
                  ),
                ],
              ),
              if (isExpanded) ...[
                Container(
                  constraints: const BoxConstraints(minHeight: 180, minWidth: 300),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E1E),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: color.withOpacity(0.4),
                      width: 1.5,
                    ),
                  ),
                  child: _buildJsonViewer(content),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJsonViewer(String content) {
    String formatted = content;
    try {
      // Intentar parsear como JSON válido
      final jsonObject = jsonDecode(content);
      formatted = const JsonEncoder.withIndent('  ').convert(jsonObject);
    } catch (e) {
      // Si no es JSON, intentar convertir Map string a JSON
      try {
        // Reemplazar formato Map Dart {key: value} a JSON {"key": value}
        String mapString = content;

        // Convertir {location_id: 707, ...} a {"location_id": 707, ...}
        mapString = mapString.replaceAllMapped(
          RegExp(r'(\w+):'),
          (match) => '"${match.group(1)}":',
        );

        final jsonObject = jsonDecode(mapString);
        formatted = const JsonEncoder.withIndent('  ').convert(jsonObject);
      } catch (e2) {
        // Si aún falla, usar como está
        formatted = content;
      }
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: _JsonSyntaxHighlighter(json: formatted),
      ),
    );
  }

  void _copyToClipboard(BuildContext context, String text, String message) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 800),
      ),
    );
  }

  Color _getStatusColor(QueueSyncStatus status) {
    return switch (status) {
      QueueSyncStatus.incomplete => Colors.blue,
      QueueSyncStatus.processing => Colors.purple,
      QueueSyncStatus.done => Colors.green,
      QueueSyncStatus.error => Colors.red,
      QueueSyncStatus.review => Colors.orange,
    };
  }

  IconData _getStatusIcon(QueueSyncStatus status) {
    return switch (status) {
      QueueSyncStatus.incomplete => Icons.schedule,
      QueueSyncStatus.processing => Icons.hourglass_bottom,
      QueueSyncStatus.done => Icons.check_circle,
      QueueSyncStatus.error => Icons.error,
      QueueSyncStatus.review => Icons.help_outline,
    };
  }

  String _getStatusLabel(QueueSyncStatus status) {
    return switch (status) {
      QueueSyncStatus.incomplete => 'Pendiente',
      QueueSyncStatus.processing => 'Procesando',
      QueueSyncStatus.done => 'Enviado',
      QueueSyncStatus.error => 'Error',
      QueueSyncStatus.review => 'Revisar',
    };
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute}:${date.second}';
  }

  String _getDisplayName(QueueItemEntity item) {
    final endpoint = item.payload['endpoint'] as String?;

    if (endpoint == '/op/api/quant_post') {
      return 'Inventario Rápido';
    }

    if (endpoint == '/op/api/send_out') {
      return item.title ?? 'Validar Expedición';
    }

    return item.operation;
  }

  Widget _buildSubtitleWithLines(String subtitle, Color color) {
    final parts = subtitle.split('|').map((p) => p.trim()).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: parts.asMap().entries.map((entry) {
        final index = entry.key;
        final text = entry.value;
        return Padding(
          padding: EdgeInsets.only(bottom: index < parts.length - 1 ? 3 : 0),
          child: Row(
            children: [
              Icon(
                index == 0 ? Icons.business : Icons.inventory_2_outlined,
                size: 13,
                color: Colors.grey[500],
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                    fontWeight: index == 0 ? FontWeight.w600 : FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSubtitleRow(IconData icon, String subtitle, Color color) {
    // Parsear subtitle: "Producto | × cantidad unid. | Ubicación"
    final parts = subtitle.split('|');
    final productPart = parts.isNotEmpty ? parts[0].trim() : '';
    final quantityPart = parts.length > 1 ? parts[1].trim() : '';
    final locationPart = parts.length > 2 ? parts[2].trim() : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Producto
        Row(
          children: [
            Icon(Icons.inventory_2_outlined, size: 13, color: Colors.grey[500]),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                productPart,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w400,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        // Cantidad
        if (quantityPart.isNotEmpty) ...[
          const SizedBox(height: 3),
          Row(
            children: [
              Icon(Icons.format_list_numbered, size: 13, color: Colors.grey[500]),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  quantityPart,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
        // Ubicación
        if (locationPart.isNotEmpty) ...[
          const SizedBox(height: 3),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 13, color: Colors.grey[500]),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  locationPart,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _formatErrorMessage(String error) {
    // Si el error contiene JSON, intentar formatearlo
    try {
      // Buscar JSON dentro del error
      final jsonMatch = RegExp(r'\{.*\}').firstMatch(error);
      if (jsonMatch != null) {
        final jsonString = jsonMatch.group(0)!;

        // Convertir Map Dart a JSON
        String mapString = jsonString;
        mapString = mapString.replaceAllMapped(
          RegExp(r'(\w+):'),
          (match) => '"${match.group(1)}":',
        );

        final jsonObject = jsonDecode(mapString);
        final formatted = const JsonEncoder.withIndent(
          '  ',
        ).convert(jsonObject);

        // Reemplazar el JSON en el error original
        return error.replaceFirst(jsonString, formatted);
      }
    } catch (e) {
      // Si falla, devolver el error como está
    }

    return error;
  }
}

class _JsonSyntaxHighlighter extends StatelessWidget {
  final String json;

  const _JsonSyntaxHighlighter({required this.json});

  @override
  Widget build(BuildContext context) {
    return SelectableText.rich(
      _buildTextSpan(json),
      style: const TextStyle(fontFamily: 'monospace', fontSize: 9, height: 1.5),
    );
  }

  TextSpan _buildTextSpan(String text) {
    final spans = <TextSpan>[];
    int i = 0;

    while (i < text.length) {
      final char = text[i];

      // String
      if (char == '"') {
        final endIndex = text.indexOf('"', i + 1);
        if (endIndex != -1) {
          final stringContent = text.substring(i, endIndex + 1);
          spans.add(
            TextSpan(
              text: stringContent,
              style: const TextStyle(color: Color(0xFFCE9178), fontSize: 11),
            ),
          );
          i = endIndex + 1;
          continue;
        }
      }

      // Numbers
      if (_isDigit(char) ||
          (char == '-' && i + 1 < text.length && _isDigit(text[i + 1]))) {
        final endIndex = _findNumberEnd(text, i);
        spans.add(
          TextSpan(
            text: text.substring(i, endIndex),
            style: const TextStyle(color: Color(0xFFB5CEA8), fontSize: 11),
          ),
        );
        i = endIndex;
        continue;
      }

      // Booleans
      if (text.startsWith('true', i) || text.startsWith('false', i)) {
        final word = text.startsWith('true', i) ? 'true' : 'false';
        spans.add(
          TextSpan(
            text: word,
            style: const TextStyle(color: Color(0xFF569CD6), fontSize: 11),
          ),
        );
        i += word.length;
        continue;
      }

      // Null
      if (text.startsWith('null', i)) {
        spans.add(
          const TextSpan(
            text: 'null',
            style: TextStyle(color: Color(0xFF569CD6), fontSize: 11),
          ),
        );
        i += 4;
        continue;
      }

      // Brackets y comillas
      if (char == '{' || char == '}' || char == '[' || char == ']') {
        spans.add(
          TextSpan(
            text: char,
            style: const TextStyle(color: Color(0xFFD4D4D4), fontSize: 11),
          ),
        );
        i++;
        continue;
      }

      // Colones y comas
      if (char == ':' || char == ',') {
        spans.add(
          TextSpan(
            text: char,
            style: const TextStyle(color: Color(0xFFD4D4D4), fontSize: 11),
          ),
        );
        i++;
        continue;
      }

      // Espacios y saltos
      if (char == ' ' || char == '\n' || char == '\t' || char == '\r') {
        final endIndex = _findWhitespaceEnd(text, i);
        spans.add(
          TextSpan(
            text: text.substring(i, endIndex),
            style: const TextStyle(fontSize: 11),
          ),
        );
        i = endIndex;
        continue;
      }

      // Resto
      spans.add(
        TextSpan(
          text: char,
          style: const TextStyle(color: Color(0xFFD4D4D4), fontSize: 11),
        ),
      );
      i++;
    }

    return TextSpan(children: spans);
  }

  bool _isDigit(String char) =>
      char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57;

  int _findNumberEnd(String text, int start) {
    int i = start;
    if (text[i] == '-') i++;
    while (i < text.length &&
        (_isDigit(text[i]) ||
            text[i] == '.' ||
            text[i] == 'e' ||
            text[i] == 'E' ||
            text[i] == '+' ||
            text[i] == '-')) {
      i++;
    }
    return i;
  }

  int _findWhitespaceEnd(String text, int start) {
    int i = start;
    while (i < text.length &&
        (text[i] == ' ' ||
            text[i] == '\n' ||
            text[i] == '\t' ||
            text[i] == '\r')) {
      i++;
    }
    return i;
  }
}

extension on _QueueItemCardState {
  void _showDeleteConfirmation(BuildContext context, QueueItemEntity item) {
    showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar item'),
        content: Text('¿Eliminar "${item.operation}" de la cola?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ).then((confirmed) async {
      if (!mounted || confirmed != true) return;

      try {
        await GetIt.I<QueueRepositoryInter>().deleteItem(item.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item eliminado de la cola'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.red,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al eliminar: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    });
  }
}
