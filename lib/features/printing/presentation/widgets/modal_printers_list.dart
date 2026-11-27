import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get/get.dart';
import '../../../../core/constants/colors.dart';
import '../../domain/entities/printer.dart';
import '../../domain/entities/printer_report.dart';
import 'package:wms_app/injection_container.dart';
import '../bloc/printing_bloc.dart';
import 'slide_to_print_button.dart';

class ModalPrintersList extends StatefulWidget {
  final List<dynamic> resIds;
  final String? model;
  final dynamic companyId;

  /// Modelo de Odoo (p.ej. 'product.product'). Si viene, solo se muestran las
  /// impresoras con algún reporte de ese modelo y, en cada una, solo esos
  /// reportes. Null = sin filtro.
  final String? modulo;

  /// Se dispara solo cuando la impresión fue exitosa. Lo usa cada pantalla para
  /// limpiar su selección (productos/ubicaciones). En error no se llama, así la
  /// selección permanece intacta.
  final VoidCallback? onPrintSuccess;

  const ModalPrintersList({
    super.key,
    required this.resIds,
    this.model,
    required this.companyId,
    this.modulo,
    this.onPrintSuccess,
  });

  static Future<void> show(
    BuildContext context, {
    required List<dynamic> resIds,
    String? model,
    required dynamic companyId,
    String? modulo,
    VoidCallback? onPrintSuccess,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      // PrintingBloc solo lo usa este modal: se crea al abrirlo y se cierra con
      // él (no vive en el MultiBlocProvider raíz). Impresora y reporte elegidos
      // no se recuerdan entre aperturas.
      builder: (context) => BlocProvider<PrintingBloc>(
        create: (_) => getIt<PrintingBloc>(),
        child: ModalPrintersList(
          resIds: resIds,
          model: model,
          companyId: companyId,
          modulo: modulo,
          onPrintSuccess: onPrintSuccess,
        ),
      ),
    );
  }

  @override
  State<ModalPrintersList> createState() => _ModalPrintersListState();
}

class _ModalPrintersListState extends State<ModalPrintersList> {
  int _copies = 1;

  @override
  void initState() {
    super.initState();
    context.read<PrintingBloc>().add(LoadPrintersEvent());
  }

  String _normalize(String value) => value.trim().toLowerCase();

  /// Deja solo los reportes cuyo `model` coincide con [ModalPrintersList.modulo]
  /// y descarta las impresoras que se quedan sin reportes.
  List<Printer> _filterByModulo(List<Printer> printers) {
    final modulo = widget.modulo;
    if (modulo == null || modulo.trim().isEmpty) return printers;
    final target = _normalize(modulo);

    return printers
        .map((printer) {
          final reports = printer.availableReports
              .where((report) => _normalize(report.model) == target)
              .toList();
          if (reports.isEmpty) return null;
          return Printer(
            printerId: printer.printerId,
            printerName: printer.printerName,
            printerType: printer.printerType,
            hostmachine: printer.hostmachine,
            availableReports: reports,
          );
        })
        .whereType<Printer>()
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return BlocListener<PrintingBloc, PrintingState>(
      listener: (context, state) {
        if (state is PrintSuccess) {
          // Impresión OK: la pantalla limpia su selección y cerramos el modal.
          widget.onPrintSuccess?.call();
          Navigator.of(context, rootNavigator: true).pop();
          Get.snackbar(
            "360 Software Informa",
            state.message,
            backgroundColor: white,
            colorText: primaryColorApp,
            icon: const Icon(Icons.error, color: Colors.green),
            isDismissible: false,
          );
        } else if (state is PrintError) {
          Get.snackbar(
            "360 Software Informa",
            state.message,
            backgroundColor: white,
            colorText: primaryColorApp,
            icon: const Icon(Icons.error, color: Colors.red),
            isDismissible: false,
          );
        }
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.7,
            decoration: const BoxDecoration(
              color: white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(25),
                topRight: Radius.circular(25),
              ),
            ),
            child: GestureDetector(
              onTap: () {}, // absorbe taps para no perder el foco
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: grey.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        const Icon(Icons.print_rounded,
                            color: primaryColorApp, size: 28),
                        const SizedBox(width: 12),
                        const Text(
                          'Impresoras Disponibles',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: primaryColorApp,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, color: grey),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.copy_outlined,
                            color: primaryColorApp, size: 20),
                        const SizedBox(width: 8),
                        const Text('Copias:',
                            style: TextStyle(
                                fontSize: 15, color: primaryColorApp)),
                        const Spacer(),
                        IconButton(
                          onPressed: _copies > 1
                              ? () => setState(() => _copies--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                          color: primaryColorApp,
                          disabledColor: grey,
                        ),
                        SizedBox(
                          width: 36,
                          child: Text(
                            '$_copies',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: primaryColorApp),
                          ),
                        ),
                        IconButton(
                          onPressed: () => setState(() => _copies++),
                          icon: const Icon(Icons.add_circle_outline),
                          color: primaryColorApp,
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  Expanded(
                    child: BlocBuilder<PrintingBloc, PrintingState>(
                      builder: (context, state) {
                        if (state is PrintersLoading) {
                          return const Center(
                            child: Text('Cargando impresoras...'),
                          );
                        } else if (state is PrintersError) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.error_outline,
                                    color: red, size: 48),
                                const SizedBox(height: 16),
                                Text(state.message,
                                    textAlign: TextAlign.center),
                                const SizedBox(height: 16),
                                ElevatedButton(
                                  onPressed: () => context
                                      .read<PrintingBloc>()
                                      .add(LoadPrintersEvent()),
                                  child: const Text('Reintentar'),
                                ),
                              ],
                            ),
                          );
                        } else if (state is PrintersLoaded ||
                            state is PrintingInProgress ||
                            state is PrintSuccess ||
                            state is PrintError) {
                          final List<Printer> printerList = _filterByModulo(
                              (state is PrintersLoaded)
                                  ? state.printers
                                  : (state is PrintSuccess)
                                      ? state.printers
                                      : context.read<PrintingBloc>().printers);

                          if (printerList.isEmpty) {
                            final modulo = widget.modulo?.trim();
                            return Center(
                              child: Text(
                                (modulo == null || modulo.isEmpty)
                                    ? 'No hay impresoras disponibles'
                                    : 'No hay impresoras con reportes para $modulo',
                                textAlign: TextAlign.center,
                              ),
                            );
                          }

                          return ListView.builder(
                            itemCount: printerList.length,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            itemBuilder: (context, index) {
                              final printer = printerList[index];
                              return _PrinterExpansionTile(
                                printer: printer,
                                resIds: widget.resIds,
                                model: widget.model,
                                companyId: widget.companyId,
                                copies: _copies,
                              );
                            },
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrinterExpansionTile extends StatelessWidget {
  final Printer printer;
  final List<dynamic> resIds;
  final String? model;
  final dynamic companyId;
  final int copies;

  const _PrinterExpansionTile({
    required this.printer,
    required this.resIds,
    this.model,
    required this.companyId,
    required this.copies,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: grey.withOpacity(0.2)),
      ),
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        shape: const RoundedRectangleBorder(side: BorderSide.none),
        collapsedShape: const RoundedRectangleBorder(side: BorderSide.none),
        leading: CircleAvatar(
          backgroundColor: primaryColorApp.withOpacity(0.1),
          child: const Icon(Icons.print, color: primaryColorApp),
        ),
        title: Text(
          printer.printerName,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Text(
          'Tipo: ${printer.printerType} | Host: ${printer.hostmachine}',
          style: const TextStyle(fontSize: 12, color: grey),
        ),
        children: printer.availableReports.map((report) {
          return _ReportTile(
            printer: printer,
            report: report,
            resIds: resIds,
            model: model,
            companyId: companyId,
            copies: copies,
          );
        }).toList(),
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  final Printer printer;
  final PrinterReport report;
  final List<dynamic> resIds;
  final String? model;
  final dynamic companyId;
  final int copies;

  const _ReportTile({
    required this.printer,
    required this.report,
    required this.resIds,
    this.model,
    required this.companyId,
    required this.copies,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PrintingBloc, PrintingState>(
      builder: (context, state) {
        final isPrintingThis = state is PrintingInProgress &&
            context.read<PrintingBloc>().selectedReport == report &&
            context.read<PrintingBloc>().selectedPrinter == printer;

        return ListTile(
          contentPadding: const EdgeInsets.only(left: 70, right: 16),
          title: Text(report.name, style: const TextStyle(fontSize: 14)),
          subtitle: Text(report.reportName,
              style: const TextStyle(fontSize: 10, color: grey)),
          trailing: IconButton(
            onPressed: (state is! PrintingInProgress)
                ? () => _confirmarImpresion(context)
                : null,
            icon: isPrintingThis
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.print_outlined,
                    color: primaryColorApp,
                  ),
          ),
        );
      },
    );
  }

  void _confirmarImpresion(BuildContext context) {
    final bloc = context.read<PrintingBloc>();
    Get.defaultDialog(
      title: 'Confirmación',
      content: Column(
        children: [
          Text(
            '¿Desea imprimir el reporte "${report.name}" en la impresora "${printer.printerName}"?',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          SlideToPrintButton(
            onSubmit: () {
              Get.back();
              _imprimir(bloc);
            },
          ),
        ],
      ),
      textCancel: 'Cancelar',
    );
  }

  void _imprimir(PrintingBloc bloc) {
    // resIds puede traer valores null (p.ej. idMove/id de un producto/batch
    // que aún no tiene ese campo asignado); `List<int>.from` con un null
    // revienta con "type 'Null' is not a subtype of type 'int'" y no hay
    // feedback para el usuario. Filtramos y validamos antes de construir el
    // evento.
    final safeResIds = resIds.whereType<int>().toList();
    if (safeResIds.isEmpty) {
      Get.snackbar(
        '360 Software Informa',
        'No se pudo imprimir: el producto/lote no tiene un identificador válido.',
        backgroundColor: white,
        colorText: primaryColorApp,
        icon: const Icon(Icons.error, color: Colors.red),
        isDismissible: false,
      );
      return;
    }

    // companyId también puede llegar null (p.ej. warehouseId nulo de un
    // pedido sin ese dato) desde algún caller que no le puso el `?? 1` de
    // respaldo; int.parse('null') lanza FormatException. tryParse + fallback
    // a 1 evita ese crash sin depender de que cada pantalla lo maneje.
    final safeCompanyId = int.tryParse(companyId.toString()) ?? 1;

    bloc.add(SelectPrinterEvent(printer));
    bloc.add(SelectReportEvent(report));
    bloc.add(ExecutePrintEvent(
        resIds: safeResIds, companyId: safeCompanyId, copies: copies));
  }
}
