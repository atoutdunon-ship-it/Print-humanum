import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;
import 'package:xml/xml.dart';

import 'pdf_builder.dart';
import 'print_service.dart';

/// Conversions locales : images ↔ PDF, texte / Word → PDF, OCR → TXT / DOCX.
class ConvertService {
  static Future<Uint8List> imagesToPdf(List<Uint8List> images, {PhotoLayout layout = PhotoLayout.une}) =>
      PdfBuilder.fromImages(images, layout: layout);

  static Future<List<Uint8List>> pdfToJpg(Uint8List pdf, {double dpi = 200}) async {
    final pngs = await PrintService.rasterize(pdf, dpi: dpi);
    return pngs.map((b) {
      final im = img.decodePng(b)!;
      return Uint8List.fromList(img.encodeJpg(im, quality: 90));
    }).toList();
  }

  /// Extraction du texte d'un .docx (paragraphes w:p, tabulations, sauts de ligne).
  static String docxText(Uint8List bytes) {
    final zip = ZipDecoder().decodeBytes(bytes);
    final entry = zip.findFile('word/document.xml');
    if (entry == null) throw const FormatException('Fichier Word invalide');
    final x = XmlDocument.parse(utf8.decode(entry.content as List<int>));
    final buf = StringBuffer();
    for (final para in x.descendants.whereType<XmlElement>().where((e) => e.name.local == 'p')) {
      for (final n in para.descendants.whereType<XmlElement>()) {
        switch (n.name.local) {
          case 't':
            buf.write(n.innerText);
          case 'tab':
            buf.write('\t');
          case 'br':
            buf.write('\n');
        }
      }
      buf.write('\n');
    }
    return buf.toString().trimRight();
  }

  static Future<Uint8List> fileToPdf(File f) async {
    final bytes = await f.readAsBytes();
    final ext = f.path.toLowerCase();
    if (ext.endsWith('.pdf')) return bytes;
    if (ext.endsWith('.txt')) return PdfBuilder.fromText(utf8.decode(bytes, allowMalformed: true));
    if (ext.endsWith('.docx')) return PdfBuilder.fromText(docxText(bytes));
    return PdfBuilder.fromImages([bytes]);
  }

  /// Génère un .docx minimal valide (Word, LibreOffice, Pages) à partir de texte.
  static Uint8List textToDocx(String text) {
    String esc(String s) => const HtmlEscape(HtmlEscapeMode.element).convert(s);
    final body = text
        .split('\n')
        .map((l) => '<w:p><w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:sz w:val="22"/></w:rPr>'
            '<w:t xml:space="preserve">${esc(l)}</w:t></w:r></w:p>')
        .join();
    const ct = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '</Types>';
    const rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
        '</Relationships>';
    final doc = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>$body'
        '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1418" w:right="1418" w:bottom="1418" w:left="1418"/></w:sectPr>'
        '</w:body></w:document>';
    final a = Archive();
    void add(String name, String content) {
      final b = utf8.encode(content);
      a.addFile(ArchiveFile(name, b.length, b));
    }

    add('[Content_Types].xml', ct);
    add('_rels/.rels', rels);
    add('word/document.xml', doc);
    return Uint8List.fromList(ZipEncoder().encode(a)!);
  }
}
