import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:printing/printing.dart';

import '../core/convert_service.dart';
import '../core/pdf_builder.dart';
import '../core/print_service.dart';
import '../theme.dart';
import 'print_sheet.dart';
import 'widgets.dart';

class PrintPage extends StatelessWidget {
  const PrintPage({super.key});

  Future<void> _docs(BuildContext context) async {
    final files = await pickFiles(ext: const ['pdf', 'docx', 'txt', 'jpg', 'jpeg', 'png', 'webp']);
    if (files.isEmpty || !context.mounted) return;
    final f = files.first;
    final pdf = await busy(context, 'Préparation du document…', () => ConvertService.fileToPdf(f));
    if (pdf != null && context.mounted) PrintSheet.open(context, pdf, p.basenameWithoutExtension(f.path));
  }

  Future<void> _photos(BuildContext context) async {
    final imgs = await pickImages();
    if (imgs.isEmpty || !context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PhotoLayoutPage(images: imgs)));
  }

  Future<void> _web(BuildContext context) async {
    final url = await askText(context, title: 'Imprimer une page web', label: 'Adresse (ex. www.service-public.fr)', ok: 'Préparer');
    if (url == null || url.isEmpty || !context.mounted) return;
    final pdf = await busy(context, 'Mise en page du site…', () => PrintService.webPageToPdf(url));
    if (pdf != null && context.mounted) PrintSheet.open(context, pdf, Uri.tryParse(url)?.host.isNotEmpty == true ? Uri.parse(url).host : 'Page web');
  }

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      title: 'Imprimer',
      lead: 'Envoyez documents, photos, pages web et notes vers toute imprimante Wi-Fi ou partagée, sans pilote supplémentaire.',
      children: [
        TileGrid(children: [
          ActionTile(title: 'Documents', subtitle: 'PDF, Word (.docx), texte et images', onTap: () => _docs(context)),
          ActionTile(title: 'Photos', subtitle: '1, 2, 4 ou 9 par page, pleine page, noir et blanc', onTap: () => _photos(context)),
          ActionTile(
            title: 'Page web',
            subtitle: PrintService.canPrintWeb ? 'Saisissez une adresse, mise en page A4 automatique' : 'Sous Windows : imprimez depuis votre navigateur',
            onTap: PrintService.canPrintWeb ? () => _web(context) : null,
          ),
          ActionTile(
            title: 'Note',
            subtitle: 'Rédigez ou collez un texte et imprimez-le proprement',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotePage())),
          ),
        ]),
        if (PrintService.canListPrinters) ...[const SizedBox(height: 16), const SectionLabel('Imprimantes détectées'), const _PrinterList()],
      ],
    );
  }
}

class _PrinterList extends StatelessWidget {
  const _PrinterList();
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Printer>>(
        future: PrintService.printers(),
        builder: (c, s) {
          if (!s.hasData) return const LinearProgressIndicator(color: PH.accent, backgroundColor: PH.navyDeep);
          if (s.data!.isEmpty) return const Text('Aucune imprimante installée sur cet ordinateur.');
          return Column(
            children: s.data!
                .map((pr) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      decoration: BoxDecoration(border: Border.all(color: PH.navyLine), borderRadius: BorderRadius.circular(6)),
                      child: Row(children: [
                        Expanded(child: Text(pr.name, style: const TextStyle(color: PH.white, fontWeight: FontWeight.w600))),
                        if (pr.isDefault) const Text('PAR DÉFAUT', style: TextStyle(color: PH.accent, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
                      ]),
                    ))
                .toList(),
          );
        },
      );
}

class PhotoLayoutPage extends StatefulWidget {
  const PhotoLayoutPage({super.key, required this.images});
  final List<Uint8List> images;
  @override
  State<PhotoLayoutPage> createState() => _PhotoLayoutPageState();
}

class _PhotoLayoutPageState extends State<PhotoLayoutPage> {
  PhotoLayout _layout = PhotoLayout.une;
  bool _gray = false;

  Future<void> _go() async {
    final pdf = await busy(context, 'Mise en page des photos…', () async {
      final gray = _gray;
      final imgs = await Future.wait(widget.images.map((b) => processImageAsync(b, filter: gray ? ImageFilter.gris : ImageFilter.original)));
      return PdfBuilder.fromImages(imgs, layout: _layout);
    });
    if (pdf != null && mounted) PrintSheet.open(context, pdf, 'Photos');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${widget.images.length} photo(s)')),
        body: PageFrame(title: 'Mise en page', children: [
          Choice<PhotoLayout>(label: 'Disposition', value: _layout, items: {for (final l in PhotoLayout.values) l: l.label}, onChanged: (v) => setState(() => _layout = v)),
          const SizedBox(height: 12),
          SwitchListTile(
            value: _gray,
            onChanged: (v) => setState(() => _gray = v),
            title: const Text('Noir et blanc (économie d\'encre)'),
            activeThumbColor: PH.white,
            activeTrackColor: PH.accent,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => ClipRRect(borderRadius: BorderRadius.circular(4), child: Image.memory(widget.images[i], height: 120, fit: BoxFit.cover, cacheHeight: 240)),
            ),
          ),
          const SizedBox(height: 24),
          Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: _go, child: const Text('Aperçu avant impression'))),
        ]),
      );
}

class NotePage extends StatefulWidget {
  const NotePage({super.key, this.initial = ''});
  final String initial;
  @override
  State<NotePage> createState() => _NotePageState();
}

class _NotePageState extends State<NotePage> {
  final _title = TextEditingController();
  late final _body = TextEditingController(text: widget.initial);
  double _size = 11;

  Future<void> _go() async {
    final pdf = await busy(context, 'Mise en page…', () => PdfBuilder.fromText(_body.text, title: _title.text, fontSize: _size));
    if (pdf != null && mounted) PrintSheet.open(context, pdf, _title.text.trim().isEmpty ? 'Note' : _title.text.trim());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Note')),
        body: PageFrame(title: 'Rédiger une note', children: [
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Titre (facultatif)')),
          const SizedBox(height: 12),
          TextField(controller: _body, minLines: 12, maxLines: 30, decoration: const InputDecoration(labelText: 'Texte', alignLabelWithHint: true)),
          const SizedBox(height: 12),
          Choice<double>(label: 'Taille du texte', value: _size, items: const {10.0: 'Petite', 11.0: 'Normale', 13.0: 'Grande', 16.0: 'Très grande'}, onChanged: (v) => setState(() => _size = v)),
          const SizedBox(height: 24),
          Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: _go, child: const Text('Aperçu avant impression'))),
        ]),
      );
}
