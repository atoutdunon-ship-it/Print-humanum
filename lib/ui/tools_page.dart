import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../core/convert_service.dart';
import '../core/library.dart';
import '../core/ocr_service.dart';
import '../core/pdf_builder.dart';
import '../core/print_service.dart';
import 'print_page.dart';
import 'print_sheet.dart';
import 'widgets.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  static Future<void> ocrFile(BuildContext context, File f) async {
    final text = await busy(context, 'Reconnaissance du texte…', () async {
      if (kindOf(f.path) == DocKind.pdf) {
        final pages = await PrintService.rasterize(await f.readAsBytes(), dpi: 220);
        final out = <String>[];
        for (final pg in pages) {
          out.add(await OcrService.recognizeBytes(pg));
        }
        return out.join('\n\n');
      }
      return OcrService.recognizeFile(f.path);
    });
    if (text != null && context.mounted) OcrResultPage.open(context, text, source: p.basenameWithoutExtension(f.path));
  }

  Future<void> _ocr(BuildContext context) async {
    final f = await pickFiles(ext: const ['jpg', 'jpeg', 'png', 'webp', 'pdf']);
    if (f.isNotEmpty && context.mounted) await ocrFile(context, f.first);
  }

  Future<void> _imgToPdf(BuildContext context) async {
    final imgs = await pickImages();
    if (imgs.isEmpty || !context.mounted) return;
    final f = await busy(context, 'Assemblage du PDF…', () async =>
        DocLibrary.instance.save(DocLibrary.instance.stamp('Images'), 'pdf', await ConvertService.imagesToPdf(imgs)));
    if (f != null && context.mounted) PrintSheet.open(context, await f.readAsBytes(), p.basenameWithoutExtension(f.path), saved: f);
  }

  Future<void> _pdfToJpg(BuildContext context) async {
    final files = await pickFiles(ext: const ['pdf']);
    if (files.isEmpty || !context.mounted) return;
    final src = files.first;
    final n = await busy(context, 'Conversion des pages…', () async {
      final jpgs = await ConvertService.pdfToJpg(await src.readAsBytes());
      final base = p.basenameWithoutExtension(src.path);
      for (var i = 0; i < jpgs.length; i++) {
        await DocLibrary.instance.save('$base page ${i + 1}', 'jpg', jpgs[i]);
      }
      return jpgs.length;
    });
    if (n != null && context.mounted) toast(context, '$n image(s) enregistrée(s) dans Documents');
  }

  Future<void> _toPdf(BuildContext context) async {
    final files = await pickFiles(ext: const ['docx', 'txt']);
    if (files.isEmpty || !context.mounted) return;
    final src = files.first;
    final f = await busy(context, 'Conversion en PDF…', () async =>
        DocLibrary.instance.save(p.basenameWithoutExtension(src.path), 'pdf', await ConvertService.fileToPdf(src)));
    if (f != null && context.mounted) PrintSheet.open(context, await f.readAsBytes(), p.basenameWithoutExtension(f.path), saved: f);
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Outils',
        lead: 'Reconnaissance de texte et conversions réalisées sur l\'appareil : aucun fichier n\'est envoyé sur Internet.',
        children: [
          const SectionLabel('Reconnaissance de texte'),
          ActionTile(title: 'Extraire le texte (OCR)', subtitle: 'Depuis une image ou un PDF numérisé, export Word, texte ou PDF', tag: 'OCR', onTap: () => _ocr(context)),
          const SizedBox(height: 8),
          const SectionLabel('Conversion'),
          TileGrid(children: [
            ActionTile(title: 'Images vers PDF', subtitle: 'Assemble plusieurs images en un seul PDF', onTap: () => _imgToPdf(context)),
            ActionTile(title: 'PDF vers JPG', subtitle: 'Une image haute définition par page', onTap: () => _pdfToJpg(context)),
            ActionTile(title: 'Word ou texte vers PDF', subtitle: 'Fichiers .docx et .txt, mise en page A4', onTap: () => _toPdf(context)),
          ]),
        ],
      );
}

class OcrResultPage extends StatefulWidget {
  const OcrResultPage({super.key, required this.text, this.source});
  final String text;
  final String? source;

  static Future<void> open(BuildContext c, String text, {String? source}) =>
      Navigator.of(c).push(MaterialPageRoute(builder: (_) => OcrResultPage(text: text, source: source)));

  @override
  State<OcrResultPage> createState() => _OcrResultPageState();
}

class _OcrResultPageState extends State<OcrResultPage> {
  late final _ctrl = TextEditingController(text: widget.text);
  String get _base => '${widget.source ?? 'Texte'} OCR';

  Future<void> _saveAs(String ext, Uint8List Function() build) async {
    final f = await DocLibrary.instance.save(_base, ext, build());
    if (mounted) toast(context, 'Enregistré : ${p.basename(f.path)}');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Texte reconnu')),
        body: Column(children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(gutter(context), 16, gutter(context), 12),
              child: TextField(
                controller: _ctrl,
                expands: true,
                maxLines: null,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(hintText: widget.text.isEmpty ? 'Aucun texte détecté.' : null),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                FilledButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: _ctrl.text));
                    if (context.mounted) toast(context, 'Texte copié');
                  },
                  child: const Text('Copier'),
                ),
                OutlinedButton(onPressed: () => _saveAs('docx', () => ConvertService.textToDocx(_ctrl.text)), child: const Text('Word')),
                OutlinedButton(onPressed: () => _saveAs('txt', () => _utf8(_ctrl.text)), child: const Text('Texte')),
                OutlinedButton(
                  onPressed: () async {
                    final pdf = await PdfBuilder.fromText(_ctrl.text);
                    if (context.mounted) PrintSheet.open(context, pdf, _base);
                  },
                  child: const Text('PDF / Imprimer'),
                ),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NotePage(initial: _ctrl.text))),
                  child: const Text('Mettre en page'),
                ),
              ]),
            ),
          ),
        ]),
      );
}

Uint8List _utf8(String s) => Uint8List.fromList(utf8.encode(s));
