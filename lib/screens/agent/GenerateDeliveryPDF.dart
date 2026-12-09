import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../config/office_contact.dart';
import '../../domain/circuit_sheet.dart';
import '../../models/commande_model.dart';
import '../../services/pdf_assets.dart';

/// Portrait circuit sheet — real bordered table, stacked phones, dense rows.
Future<void> printAndShowPDF({
  required List<CommandeModel> orders,
  required String livreurName,
  required String vehicleLabel,
  required DateTime date,
  required String bonLivraison,
}) async {
  final sorted = sortCircuitOrders(orders);
  final logoBytes = await loadPdfLogoBytes();
  final theme = await loadPdfTheme();
  final pdf = pw.Document(
    title: bonLivraison,
    author: OfficeContact.name,
    theme: theme,
  );

  final headerBg = PdfColor.fromInt(0xFFEDE6DC);
  final dayLabel = DateFormat('yyyy-MM-dd').format(date);

  final columnWidths = <int, pw.TableColumnWidth>{
    for (var i = 0; i < kCircuitColumns.length; i++)
      i: pw.FlexColumnWidth(kCircuitColumnFlex[kCircuitColumns[i].key] ?? 1),
  };

  final pages = chunkCircuitOrders(sorted);
  for (var pageIndex = 0; pageIndex < pages.length; pageIndex++) {
    final pageOrders = pages[pageIndex];
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(8, 10, 8, 18),
        theme: theme,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (logoBytes != null) ...[
                    pw.Image(pw.MemoryImage(logoBytes), width: 36, height: 36),
                    pw.SizedBox(width: 6),
                  ],
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          OfficeContact.name,
                          style: pw.TextStyle(
                            fontSize: 11,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          OfficeContact.address,
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                        pw.Text(
                          'MF ${OfficeContact.matriculeFiscal}',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        bonLivraison,
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        '${sorted.length} Colis',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Livreur : $livreurName',
                        style: const pw.TextStyle(fontSize: 7.5),
                      ),
                      pw.Text(
                        'Véhicule : $vehicleLabel',
                        style: const pw.TextStyle(fontSize: 7.5),
                      ),
                      pw.Text(
                        'Date : $dayLabel',
                        style: const pw.TextStyle(fontSize: 7.5),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headers: [for (final column in kCircuitColumns) column.label],
                data: [
                  for (final order in pageOrders)
                    [
                      for (final column in kCircuitColumns)
                        circuitCell(order, column.key),
                    ],
                ],
                columnWidths: columnWidths,
                border: pw.TableBorder.all(color: PdfColors.black, width: 0.5),
                headerDecoration: pw.BoxDecoration(color: headerBg),
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 7,
                ),
                headerAlignment: pw.Alignment.centerLeft,
                cellStyle: const pw.TextStyle(fontSize: 7.5, lineSpacing: 1),
                cellAlignment: pw.Alignment.centerLeft,
                cellPadding: const pw.EdgeInsets.symmetric(
                  vertical: 2,
                  horizontal: 2,
                ),
              ),
              pw.Spacer(),
              pw.Text(
                'Page: ${pageIndex + 1}/${pages.length}',
                style: const pw.TextStyle(fontSize: 8),
              ),
            ],
          );
        },
      ),
    );
  }

  final bytes = await pdf.save();
  await Printing.sharePdf(
    bytes: bytes,
    filename: 'circuit-$bonLivraison.pdf',
  );
}
