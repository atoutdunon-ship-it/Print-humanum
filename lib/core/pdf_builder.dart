import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

enum ImageFilter { original, gris, noirBlanc, contraste }

extension ImageFilterLabel on ImageFilter {
  String get label => const {
        ImageFilter.original: 'Original',
        ImageFilter.gris: 'Niveaux de gris',
        ImageFilter.noirBlanc: 'Noir et blanc',
        ImageFilter.contraste: 'Document net',
      }[this]!;
}

/// Traitement d'image hors thread UI (Isolate.run côté appelant).
Uint8List processImage(Uint8List src, {ImageFilter filter = ImageFilter.original, int quarterTurns = 0, int maxSide = 2600}) {
  var im = img.decodeImage(src);
  if (im == null) return src;
  im = img.bakeOrientation(im);
  if (im.width > maxSide || im.height > maxSide) {
    im = im.width >= im.height ? img.copyResize(im, width: maxSide) : img.copyResize(im, height: maxSide);
  }
  final turns = quarterTurns % 4;
  if (turns != 0) im = img.copyRotate(im, angle: 90 * turns);
  switch (filter) {
    case ImageFilter.original:
      break;
    case ImageFilter.gris:
      im = img.grayscale(im);
    case ImageFilter.noirBlanc:
      im = img.grayscale(im);
      im = img.luminanceThreshold(im, threshold: 0.6);
    case ImageFilter.contraste:
      im = img.grayscale(im);
      im = img.adjustColor(im, contrast: 1.6, brightness: 1.08);
  }
  return Uint8List.fromList(img.encodeJpg(im, quality: 88));
}

/// Variante asynchrone sur isolate dédié (fonction de haut niveau : contexte de capture minimal).
Future<Uint8List> processImageAsync(Uint8List src, {ImageFilter filter = ImageFilter.original, int quarterTurns = 0}) =>
    Isolate.run(() => processImage(src, filter: filter, quarterTurns: quarterTurns));

enum PhotoLayout { une, deux, quatre, neuf, pleinePage }

extension PhotoLayoutLabel on PhotoLayout {
  String get label => const {
        PhotoLayout.une: '1 par page',
        PhotoLayout.deux: '2 par page',
        PhotoLayout.quatre: '4 par page',
        PhotoLayout.neuf: '9 par page',
        PhotoLayout.pleinePage: 'Pleine page (sans marge)',
      }[this]!;
  int get perPage => const {PhotoLayout.une: 1, PhotoLayout.deux: 2, PhotoLayout.quatre: 4, PhotoLayout.neuf: 9, PhotoLayout.pleinePage: 1}[this]!;
}

/// Police Inter embarquée (Unicode complet : accents, œ, ’, €).
class PdfFonts {
  static pw.ThemeData? _theme;
  static Future<pw.ThemeData> theme() async {
    if (_theme != null) return _theme!;
    final r = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Regular.ttf'));
    final b = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Bold.ttf'));
    return _theme = pw.ThemeData.withFont(base: r, bold: b, italic: r, boldItalic: b);
  }

  static Future<pw.Document> doc(String title) async => pw.Document(title: title, creator: 'Print Humanum', theme: await theme());
}

class PdfBuilder {
  static Future<Uint8List> fromImages(List<Uint8List> images, {PdfPageFormat format = PdfPageFormat.a4, PhotoLayout layout = PhotoLayout.une}) async {
    final doc = await PdfFonts.doc('Print Humanum');
    final per = layout.perPage;
    final margin = layout == PhotoLayout.pleinePage ? 0.0 : 24.0;
    final cols = per == 1 ? 1 : (per == 2 ? 1 : (per == 4 ? 2 : 3));
    for (var i = 0; i < images.length; i += per) {
      final chunk = images.sublist(i, (i + per).clamp(0, images.length));
      doc.addPage(pw.Page(
        pageFormat: format.copyWith(marginLeft: margin, marginRight: margin, marginTop: margin, marginBottom: margin),
        build: (_) {
          if (per == 1) {
            return pw.Center(child: pw.Image(pw.MemoryImage(chunk.first), fit: layout == PhotoLayout.pleinePage ? pw.BoxFit.cover : pw.BoxFit.contain));
          }
          final rows = (per / cols).ceil();
          return pw.Column(
            children: List.generate(rows, (r) {
              return pw.Expanded(
                child: pw.Row(
                  children: List.generate(cols, (c) {
                    final idx = r * cols + c;
                    return pw.Expanded(
                      child: pw.Padding(
                        padding: const pw.EdgeInsets.all(6),
                        child: idx < chunk.length ? pw.Image(pw.MemoryImage(chunk[idx]), fit: pw.BoxFit.contain) : pw.SizedBox(),
                      ),
                    );
                  }),
                ),
              );
            }),
          );
        },
      ));
    }
    return doc.save();
  }

  static Future<Uint8List> fromText(String text, {String? title, PdfPageFormat format = PdfPageFormat.a4, double fontSize = 11}) async {
    final doc = await PdfFonts.doc(title ?? 'Note');
    final paragraphs = text.split(RegExp(r'\n')).toList();
    doc.addPage(pw.MultiPage(
      pageFormat: format.copyWith(marginLeft: 56, marginRight: 56, marginTop: 56, marginBottom: 56),
      build: (_) => [
        if (title != null && title.trim().isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 16),
            child: pw.Text(title.trim(), style: pw.TextStyle(fontSize: fontSize * 1.8, fontWeight: pw.FontWeight.bold)),
          ),
        ...paragraphs.map((l) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Text(l.isEmpty ? ' ' : l, style: pw.TextStyle(fontSize: fontSize, lineSpacing: 2)),
            )),
      ],
    ));
    return doc.save();
  }
}
