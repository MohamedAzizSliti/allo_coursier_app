import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../config/office_contact.dart';
import '../domain/colis_print_amounts.dart';
import '../domain/monthly_invoice.dart';
import '../models/commande_model.dart';
import '../models/parcel_status.dart';
import 'auth_service.dart';
import 'pdf_assets.dart';

const _brown = PdfColor.fromInt(0xFF6D4C41);
const _muted = PdfColor.fromInt(0xFF6D5F57);
const _ink = PdfColor.fromInt(0xFF3E2723);
const _tableBorder = PdfColor.fromInt(0xFFD9C7A7);
const _tableHeader = PdfColor.fromInt(0xFFEDE0C8);

class _ExpediteurContact {
  const _ExpediteurContact({required this.name, this.phone});
  final String name;
  final String? phone;
}

/// Single-order PDF — same fields as web `single-order-pdf.tsx`, on A4.
/// Returns `false` when generation or the print sheet fails.
Future<bool> showPdfPreview(CommandeModel order) =>
    showOrdersPdfPreview([order]);

/// Multi-select print: one A4 bordereau page per commande (same layout as image).
/// Returns `false` when [orders] is empty or generation fails (never silent to callers).
Future<bool> showOrdersPdfPreview(List<CommandeModel> orders) async {
  if (orders.isEmpty) return false;
  try {
    final pdf = await buildOrdersPdfDocument(orders);
    // Save once — Android PrintManager may call [onLayout] more than once;
    // re-saving the same [pw.Document] yields an empty/invalid PDF sheet.
    // Yield once so the Colis spinner can paint before the CPU-heavy encode.
    await Future<void>.delayed(Duration.zero);
    final bytes = await pdf.save();
    if (bytes.isEmpty) {
      debugPrint('Error generating PDF: empty bytes');
      return false;
    }
    final filename = orders.length == 1
        ? 'commande-${orders.first.id}.pdf'
        : 'commandes-${orders.length}.pdf';
    // Android PrintManager often shows "Sorry, that didn't work" with no
    // printer / broken second onLayout pass — share sheet is reliable (same
    // as circuit PDF).
    if (!kIsWeb && Platform.isAndroid) {
      await Printing.sharePdf(bytes: bytes, filename: filename);
    } else {
      await Printing.layoutPdf(
        name: filename,
        onLayout: (_) async => bytes,
      );
    }
    return true;
  } catch (e) {
    debugPrint('Error generating PDF: $e');
    return false;
  }
}

/// Builds the PDF document used by [showOrdersPdfPreview].
///
/// Set [resolveExpediteur] to false in unit tests to skip network lookups.
Future<pw.Document> buildOrdersPdfDocument(
  List<CommandeModel> orders, {
  bool resolveExpediteur = true,
}) async {
  final logoFuture = loadPdfLogoBytes();
  final themeFuture = loadPdfTheme();
  final contacts = <String, _ExpediteurContact>{};

  if (resolveExpediteur) {
    final ids = orders
        .map((o) => o.expediteurId.trim())
        .where((id) => id.isNotEmpty)
        .toSet();
    // Parallel lookups — sequential awaits made 25-colis print crawl.
    final resolved = await Future.wait(ids.map((id) async {
      try {
        final user = await UserApiService().getUser(id);
        final phone = user.phone?.trim();
        return MapEntry(
          id,
          _ExpediteurContact(
            name: user.name.trim().isNotEmpty ? user.name.trim() : '',
            phone: (phone != null && phone.isNotEmpty) ? phone : null,
          ),
        );
      } catch (_) {
        return null;
      }
    }));
    for (final entry in resolved) {
      if (entry != null) contacts[entry.key] = entry.value;
    }
  }

  final logoBytes = await logoFuture;
  final theme = await themeFuture;
  final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
  final dayFmt = DateFormat('dd/MM/yyyy');

  String fmtDateTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '-';
    final parsed = DateTime.tryParse(raw);
    return parsed == null ? raw : dateFmt.format(parsed.toLocal());
  }

  String fmtDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '-';
    final parsed = DateTime.tryParse(raw);
    return parsed == null ? raw : dayFmt.format(parsed.toLocal());
  }

  final title = orders.length == 1
      ? 'Commande ${orders.first.id}'
      : 'Commandes (${orders.length})';
  final pdf = pw.Document(
    title: title,
    author: OfficeContact.name,
    theme: theme,
  );

  // Native PDF QR (BarcodeWidget) — avoids 25× Flutter QrPainter rasterization.
  final qr = pw.Barcode.qrCode();

  for (final order in orders) {
    final resolved = contacts[order.expediteurId.trim()];
    final expediteurName = (resolved?.name.isNotEmpty ?? false)
        ? resolved!.name
        : order.expediteurName;
    final expediteurPhone = resolved?.phone;
    final orderId = order.displayId.isNotEmpty ? order.displayId : order.id;
    final amounts = colisPrintAmounts(
      order.produitPrixTotal,
      order.fraisLivraison,
    );

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        theme: theme,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (logoBytes != null)
                    pw.Image(
                      pw.MemoryImage(logoBytes),
                      width: 64,
                      height: 64,
                    ),
                  if (logoBytes != null) pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          OfficeContact.name,
                          style: pw.TextStyle(
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                            color: _brown,
                          ),
                        ),
                        pw.Text(
                          OfficeContact.phoneDisplay,
                          style: const pw.TextStyle(color: _muted, fontSize: 10),
                        ),
                        pw.Text(
                          'MF ${OfficeContact.matriculeFiscal}',
                          style: const pw.TextStyle(color: _muted, fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                  pw.BarcodeWidget(
                    barcode: qr,
                    data: order.id,
                    width: 90,
                    height: 90,
                    drawText: false,
                  ),
                ],
              ),
              pw.SizedBox(height: 14),
              _field('Commande N°', orderId),
              _field('Date', fmtDateTime(order.date)),
              _field('Livraison prévue', fmtDate(order.deliveryDate)),
              _section('Client'),
              _field('Nom', order.clientNom),
              _field('Téléphone', order.clientTelephone),
              _field('Adresse', order.clientAdresse),
              _field(
                'Ville / Gouvernorat',
                '${order.clientVille}, ${order.clientGouvernorat}',
              ),
              _section('Produit'),
              _field('Nom', order.produitNom),
              _field('Fragile', order.produitFragile ? 'Oui' : 'Non'),
              _field(
                'Ouvrir avant paiement',
                order.produitOuvrirAvantPaiement ? 'Oui' : 'Non',
              ),
              if (order.produitList.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                _productTable(order.produitList),
              ],
              _field(
                'Commande',
                '${amounts.commande.toStringAsFixed(2)} TND',
              ),
              _field(
                '19%',
                '${amounts.tax19.toStringAsFixed(2)} TND',
              ),
              _field(
                'Frais de livraison',
                '${amounts.fee.toStringAsFixed(2)} TND',
              ),
              _field(
                'Total',
                '${amounts.total.toStringAsFixed(2)} TND',
              ),
              _section('Expéditeur'),
              _field('Nom', expediteurName),
              _field('Téléphone', expediteurPhone ?? '-'),
              pw.Spacer(),
              pw.Text(
                '${OfficeContact.address}\nMF ${OfficeContact.matriculeFiscal}',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          );
        },
      ),
    );
  }

  return pdf;
}

pw.Widget _field(String label, String value) {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 120,
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: _ink,
              fontSize: 10,
            ),
          ),
        ),
        pw.Expanded(
          child: pw.Text(
            value,
            style: const pw.TextStyle(color: _ink, fontSize: 10),
          ),
        ),
      ],
    ),
  );
}

pw.Widget _section(String title) {
  return pw.Container(
    margin: const pw.EdgeInsets.only(top: 10, bottom: 4),
    padding: const pw.EdgeInsets.all(4),
    color: _brown,
    child: pw.Text(
      title,
      style: pw.TextStyle(
        fontSize: 11,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
    ),
  );
}

pw.Widget _productTable(List<Map<String, dynamic>> products) {
  return pw.Container(
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _tableBorder, width: 1),
    ),
    child: pw.Column(
      children: [
        pw.Container(
          color: _tableHeader,
          child: pw.Row(
            children: [
              _th('Produit'),
              _th('Quantité (kg)'),
              _th('Prix/Kg'),
            ],
          ),
        ),
        for (final p in products)
          pw.Container(
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: _tableBorder, width: 1),
              ),
            ),
            child: pw.Row(
              children: [
                _td('${p['name'] ?? ''}'),
                _td('${p['quantity'] ?? ''}'),
                _td(
                  ((p['pricePerKilo'] as num?)?.toDouble() ?? 0)
                      .toStringAsFixed(2),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

pw.Widget _th(String text) {
  return pw.Expanded(
    child: pw.Padding(
      padding: const pw.EdgeInsets.all(3),
      child: pw.Text(
        text,
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
      ),
    ),
  );
}

pw.Widget _td(String text) {
  return pw.Expanded(
    child: pw.Padding(
      padding: const pw.EdgeInsets.all(3),
      child: pw.Text(text, style: const pw.TextStyle(fontSize: 10)),
    ),
  );
}

/// Monthly facture for an expéditeur: table of parcels + livré + totals.
Future<void> showMonthlyInvoicePdf({
  required MonthlyInvoiceTotals invoice,
  required int year,
  required int month,
  String? expediteurName,
}) async {
  try {
    final logoBytes = await loadPdfLogoBytes();
    final theme = await loadPdfTheme();
    final monthLabel = DateFormat('MMMM yyyy', 'fr').format(DateTime(year, month));
    final dayFmt = DateFormat('dd/MM/yyyy');
    final pdf = pw.Document(
      title: 'Facture $monthLabel',
      author: OfficeContact.name,
      theme: theme,
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        theme: theme,
        build: (context) => [
          pw.Row(
            children: [
              if (logoBytes != null) ...[
                pw.Image(pw.MemoryImage(logoBytes), width: 56, height: 56),
                pw.SizedBox(width: 12),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      OfficeContact.name,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: _brown,
                      ),
                    ),
                    pw.Text(
                      'Facture - $monthLabel',
                      style: const pw.TextStyle(color: _muted, fontSize: 11),
                    ),
                    if (expediteurName != null && expediteurName.trim().isNotEmpty)
                      pw.Text(
                        expediteurName,
                        style: const pw.TextStyle(color: _ink, fontSize: 11),
                      ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: const [
              'N°',
              'Client',
              'Date',
              'Livré',
              'Payé',
              'Prix colis',
            ],
            data: [
              for (final o in invoice.rows)
                [
                  o.displayId,
                  o.clientNom,
                  () {
                    final raw = o.deliveryDate ?? o.date;
                    final parsed = raw == null ? null : DateTime.tryParse(raw);
                    return parsed == null ? '-' : dayFmt.format(parsed.toLocal());
                  }(),
                  parseParcelStatus(o.status) == ParcelStatus.livrer ? 'Oui' : 'Non',
                  o.paid ? 'Oui' : 'Non',
                  o.produitPrixTotal.toStringAsFixed(2),
                ],
            ],
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: _ink,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8, color: _ink),
            headerDecoration: const pw.BoxDecoration(color: _tableHeader),
            border: pw.TableBorder.all(color: _tableBorder, width: 0.5),
            cellAlignment: pw.Alignment.centerLeft,
          ),
          pw.SizedBox(height: 14),
          _field('Colis livrés', '${invoice.deliveredCount} / ${invoice.rows.length}'),
          _field('Total prix colis', '${invoice.parcelTotal.toStringAsFixed(2)} TND'),
        ],
      ),
    );

    final bytes = await pdf.save();
    if (!kIsWeb && Platform.isAndroid) {
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'facture-$year-$month.pdf',
      );
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    }
  } catch (e) {
    debugPrint('Error generating monthly invoice PDF: $e');
  }
}
