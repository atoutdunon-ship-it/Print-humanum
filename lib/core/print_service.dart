import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show BuildContext;
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Impression via les spoolers natifs :
/// Android → Print Framework (Mopria / service constructeur), Windows → spouleur Win32, macOS → CUPS/AirPrint.
class PrintService {
  static bool get canListPrinters => Platform.isWindows || Platform.isMacOS;
  static bool get canPrintWeb => !Platform.isWindows; // convertHtml : Android / macOS

  /// Dialogue système (choix imprimante, copies, recto-verso, bac…).
  static Future<bool> printWithDialog(Uint8List pdf, {String name = 'Print Humanum'}) async =>
      await Printing.layoutPdf(onLayout: (_) async => pdf, name: name, usePrinterSettings: true);

  static Future<List<Printer>> printers() async {
    if (!canListPrinters) return const [];
    final list = await Printing.listPrinters();
    return list.where((p) => p.isAvailable).toList();
  }

  /// Impression directe sans dialogue (bureau), imprimante mémorisée.
  static Future<bool> printDirect(Printer printer, Uint8List pdf, {String name = 'Print Humanum'}) async =>
      await Printing.directPrintPdf(printer: printer, onLayout: (_) async => pdf, name: name, usePrinterSettings: true);

  static Future<Printer?> pickPrinter(BuildContext context) async {
    if (!canListPrinters) return null;
    return Printing.pickPrinter(context: context, title: 'Choisir une imprimante');
  }

  static Future<Uint8List> webPageToPdf(String url, {PdfPageFormat format = PdfPageFormat.a4}) async {
    final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
    final res = await http.get(uri, headers: {'User-Agent': 'Mozilla/5.0 PrintHumanum'});
    if (res.statusCode >= 400) throw HttpException('Page inaccessible (${res.statusCode})', uri: uri);
    return Printing.convertHtml(format: format, html: res.body, baseUrl: uri.toString());
  }

  static Future<void> share(Uint8List bytes, String filename) => Printing.sharePdf(bytes: bytes, filename: filename);

  /// Rasterisation PDF → images PNG (OCR, conversion PDF → JPG, aperçu).
  static Future<List<Uint8List>> rasterize(Uint8List pdf, {double dpi = 200}) async {
    final out = <Uint8List>[];
    await for (final page in Printing.raster(pdf, dpi: dpi)) {
      out.add(await page.toPng());
    }
    return out;
  }
}
