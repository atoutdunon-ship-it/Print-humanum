import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_builder.dart';

/// Modèles imprimables générés en vectoriel (net à toute résolution).
enum PrintTemplate { ligne, quadrille, pointille, calendrier, semaine, taches, etiquettes, carte }

extension PrintTemplateInfo on PrintTemplate {
  String get title => const {
        PrintTemplate.ligne: 'Papier ligné',
        PrintTemplate.quadrille: 'Papier quadrillé 5 mm',
        PrintTemplate.pointille: 'Papier pointillé',
        PrintTemplate.calendrier: 'Calendrier mensuel',
        PrintTemplate.semaine: 'Planning hebdomadaire',
        PrintTemplate.taches: 'Liste de tâches',
        PrintTemplate.etiquettes: 'Planche d\'étiquettes 3 × 8',
        PrintTemplate.carte: 'Carte de vœux pliée',
      }[this]!;

  String get subtitle => const {
        PrintTemplate.ligne: 'Interligne 8 mm, marge rouge',
        PrintTemplate.quadrille: 'Grille fine pour schémas et calculs',
        PrintTemplate.pointille: 'Bullet journal, croquis',
        PrintTemplate.calendrier: 'Mois au choix, semaines du lundi',
        PrintTemplate.semaine: 'Lundi → dimanche, 7 h → 20 h',
        PrintTemplate.taches: '25 cases à cocher',
        PrintTemplate.etiquettes: 'Format 70 × 37 mm, texte répété',
        PrintTemplate.carte: 'A4 plié en quatre, recto et intérieur',
      }[this]!;

  bool get needsText => this == PrintTemplate.etiquettes || this == PrintTemplate.carte || this == PrintTemplate.taches;
  bool get needsMonth => this == PrintTemplate.calendrier;
}

class TemplateOptions {
  TemplateOptions({this.title = '', this.text = '', DateTime? month}) : month = month ?? DateTime.now();
  String title;
  String text;
  DateTime month;
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

const _lineColor = PdfColor.fromInt(0xFF9DB4D9);
const _navy = PdfColor.fromInt(0xFF0A1F44);

Future<Uint8List> buildTemplate(PrintTemplate t, TemplateOptions o) async {
  final doc = await PdfFonts.doc(t.title);
  const f = PdfPageFormat.a4;

  pw.Widget header(String s) => s.trim().isEmpty
      ? pw.SizedBox()
      : pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 10),
          child: pw.Text(s, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: _navy)),
        );

  switch (t) {
    case PrintTemplate.ligne:
    case PrintTemplate.quadrille:
    case PrintTemplate.pointille:
      doc.addPage(pw.Page(
        pageFormat: f.copyWith(marginTop: 0, marginBottom: 0, marginLeft: 0, marginRight: 0),
        build: (_) => pw.CustomPaint(
          size: PdfPoint(f.width, f.height),
          painter: (c, size) {
            final mm = PdfPageFormat.mm;
            if (t == PrintTemplate.ligne) {
              c
                ..setStrokeColor(_lineColor)
                ..setLineWidth(0.5);
              for (var y = 30 * mm; y < size.y - 15 * mm; y += 8 * mm) {
                c.drawLine(15 * mm, y, size.x - 15 * mm, y);
              }
              c.strokePath();
              c
                ..setStrokeColor(const PdfColor.fromInt(0xFFE07070))
                ..setLineWidth(0.8);
              c.drawLine(30 * mm, 10 * mm, 30 * mm, size.y - 10 * mm);
              c.strokePath();
            } else if (t == PrintTemplate.quadrille) {
              c
                ..setStrokeColor(_lineColor)
                ..setLineWidth(0.3);
              for (var x = 10 * mm; x <= size.x - 10 * mm; x += 5 * mm) {
                c.drawLine(x, 10 * mm, x, size.y - 10 * mm);
              }
              for (var y = 10 * mm; y <= size.y - 10 * mm; y += 5 * mm) {
                c.drawLine(10 * mm, y, size.x - 10 * mm, y);
              }
              c.strokePath();
            } else {
              c.setFillColor(_lineColor);
              for (var x = 10 * mm; x <= size.x - 10 * mm; x += 5 * mm) {
                for (var y = 10 * mm; y <= size.y - 10 * mm; y += 5 * mm) {
                  c.drawEllipse(x, y, 0.35 * mm, 0.35 * mm);
                }
              }
              c.fillPath();
            }
          },
        ),
      ));

    case PrintTemplate.calendrier:
      final m = DateTime(o.month.year, o.month.month);
      final days = DateTime(m.year, m.month + 1, 0).day;
      final lead = m.weekday - 1;
      final cells = ((lead + days) / 7).ceil() * 7;
      doc.addPage(pw.Page(
        pageFormat: f.landscape.copyWith(marginLeft: 28, marginRight: 28, marginTop: 28, marginBottom: 28),
        build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(_cap(DateFormat('MMMM yyyy', 'fr_FR').format(m)),
              style: pw.TextStyle(fontSize: 30, fontWeight: pw.FontWeight.bold, color: _navy)),
          pw.SizedBox(height: 10),
          pw.Row(
            children: const ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche']
                .map((d) => pw.Expanded(
                      child: pw.Container(
                        color: _navy,
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(d, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10)),
                      ),
                    ))
                .toList(),
          ),
          pw.Expanded(
            child: pw.Column(
              children: List.generate(cells ~/ 7, (r) {
                return pw.Expanded(
                  child: pw.Row(
                    children: List.generate(7, (c) {
                      final n = r * 7 + c - lead + 1;
                      return pw.Expanded(
                        child: pw.Container(
                          decoration: pw.BoxDecoration(border: pw.Border.all(color: _lineColor, width: 0.6)),
                          padding: const pw.EdgeInsets.all(4),
                          alignment: pw.Alignment.topLeft,
                          child: n >= 1 && n <= days ? pw.Text('$n', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)) : pw.SizedBox(),
                        ),
                      );
                    }),
                  ),
                );
              }),
            ),
          ),
        ]),
      ));

    case PrintTemplate.semaine:
      final hours = List.generate(14, (i) => 7 + i);
      doc.addPage(pw.Page(
        pageFormat: f.landscape.copyWith(marginLeft: 24, marginRight: 24, marginTop: 24, marginBottom: 24),
        build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          header(o.title.isEmpty ? 'Planning de la semaine' : o.title),
          pw.Expanded(
            child: pw.Table(
              border: pw.TableBorder.all(color: _lineColor, width: 0.5),
              columnWidths: {0: const pw.FixedColumnWidth(40)},
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: _navy),
                  children: ['', 'Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim']
                      .map((d) => pw.Padding(
                            padding: const pw.EdgeInsets.all(4),
                            child: pw.Text(d, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10)),
                          ))
                      .toList(),
                ),
                ...hours.map((h) => pw.TableRow(
                      children: [
                        pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text('$h h', style: const pw.TextStyle(fontSize: 9))),
                        ...List.generate(7, (_) => pw.SizedBox(height: 30)),
                      ],
                    )),
              ],
            ),
          ),
        ]),
      ));

    case PrintTemplate.taches:
      final items = o.text.split('\n').where((l) => l.trim().isNotEmpty).toList();
      doc.addPage(pw.Page(
        pageFormat: f.copyWith(marginLeft: 48, marginRight: 48, marginTop: 48, marginBottom: 48),
        build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          header(o.title.isEmpty ? 'Liste de tâches' : o.title),
          ...List.generate(25, (i) => pw.Container(
                height: 27,
                decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _lineColor, width: 0.5))),
                child: pw.Row(children: [
                  pw.Container(width: 12, height: 12, decoration: pw.BoxDecoration(border: pw.Border.all(color: _navy, width: 1))),
                  pw.SizedBox(width: 10),
                  pw.Text(i < items.length ? items[i] : '', style: const pw.TextStyle(fontSize: 12)),
                ]),
              )),
        ]),
      ));

    case PrintTemplate.etiquettes:
      final label = o.text.trim().isEmpty ? o.title : o.text.trim();
      final mm = PdfPageFormat.mm;
      doc.addPage(pw.Page(
        pageFormat: f.copyWith(marginLeft: 0, marginRight: 0, marginTop: 0, marginBottom: 0),
        build: (_) => pw.Padding(
          padding: pw.EdgeInsets.symmetric(vertical: (297 - 8 * 37) / 2 * mm),
          child: pw.Column(
            children: List.generate(8, (_) => pw.Row(
                  children: List.generate(3, (_) => pw.Container(
                        width: 70 * mm,
                        height: 37 * mm,
                        alignment: pw.Alignment.center,
                        padding: const pw.EdgeInsets.all(8),
                        decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey300, width: 0.3)),
                        child: pw.Text(label, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 11)),
                      )),
                )),
          ),
        ),
      ));

    case PrintTemplate.carte:
      // A4 plié en 4 : panneau haut à l'envers (intérieur), panneau bas-droit = recto.
      doc.addPage(pw.Page(
        pageFormat: f.copyWith(marginLeft: 0, marginRight: 0, marginTop: 0, marginBottom: 0),
        build: (_) => pw.Column(children: [
          pw.Expanded(
            child: pw.Transform.rotateBox(
              angle: 3.14159265,
              child: pw.Center(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.all(40),
                  child: pw.Text(o.text, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 16, color: _navy)),
                ),
              ),
            ),
          ),
          pw.Divider(color: PdfColors.grey300, thickness: 0.3, height: 0),
          pw.Expanded(
            child: pw.Row(children: [
              pw.Expanded(
                child: pw.Center(child: pw.Text('Print Humanum', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600))),
              ),
              pw.Container(width: 0.3, color: PdfColors.grey300),
              pw.Expanded(
                child: pw.Container(
                  color: _navy,
                  alignment: pw.Alignment.center,
                  padding: const pw.EdgeInsets.all(24),
                  child: pw.Text(o.title.isEmpty ? 'Meilleurs vœux' : o.title,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                ),
              ),
            ]),
          ),
        ]),
      ));
  }
  return doc.save();
}
