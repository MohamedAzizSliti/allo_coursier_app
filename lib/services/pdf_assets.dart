import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Shared PDF asset helpers (logo + Unicode fonts).
Future<Uint8List?> loadPdfLogoBytes() async {
  try {
    final data = await rootBundle.load('assets/images/logo.png');
    return data.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

pw.ThemeData? _cachedTheme;

/// Bundled Open Sans first (offline / no AssetManifest network). Falls back to
/// Google Fonts download, then Helvetica.
Future<pw.ThemeData> loadPdfTheme() async {
  if (_cachedTheme != null) return _cachedTheme!;

  try {
    final baseData = await rootBundle.load('assets/fonts/OpenSans-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/OpenSans-Bold.ttf');
    _cachedTheme = pw.ThemeData.withFont(
      base: pw.Font.ttf(baseData),
      bold: pw.Font.ttf(boldData),
    );
    return _cachedTheme!;
  } catch (e) {
    debugPrint('[pdf] bundled Open Sans failed: $e');
  }

  try {
    final base = await PdfGoogleFonts.openSansRegular();
    final bold = await PdfGoogleFonts.openSansBold();
    _cachedTheme = pw.ThemeData.withFont(base: base, bold: bold);
    return _cachedTheme!;
  } catch (e) {
    debugPrint('[pdf] PdfGoogleFonts failed: $e');
  }

  _cachedTheme = pw.ThemeData.withFont(
    base: pw.Font.helvetica(),
    bold: pw.Font.helveticaBold(),
  );
  return _cachedTheme!;
}
