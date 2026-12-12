import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';

import '../core/escl_scanner.dart';
import '../core/library.dart';
import '../core/ocr_service.dart';
import '../core/pdf_builder.dart';
import '../theme.dart';
import 'print_sheet.dart';
import 'tools_page.dart';
import 'widgets.dart';

class ScanPage extends StatelessWidget {
  const ScanPage({super.key});

  Future<void> _camera(BuildContext context) async {
    final scanner = DocumentScanner(
      options: DocumentScannerOptions(mode: ScannerMode.full, pageLimit: 30, isGalleryImport: true), // format JPEG par défaut
    );
    try {
      // Accès dynamique : tolère les évolutions de signature (images nullable ou non) entre versions du plugin.
      final dynamic res = await scanner.scanDocument();
      final paths = List<String>.from((res.images as List?) ?? const <String>[]);
      final pages = await Future.wait(paths.map((path) => File(path).readAsBytes()));
      if (pages.isNotEmpty && context.mounted) ScanEditor.open(context, pages);
    } catch (e) {
      if (context.mounted && '$e'.toLowerCase().contains('cancel') == false) toast(context, 'Numérisation interrompue');
    } finally {
      scanner.close();
    }
  }

  Future<void> _import(BuildContext context) async {
    final imgs = await pickImages();
    if (imgs.isNotEmpty && context.mounted) ScanEditor.open(context, imgs);
  }

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Scanner',
        lead: 'Numérisez avec la caméra, depuis le scanner de votre imprimante multifonction, ou à partir d\'images existantes.',
        children: [
          TileGrid(children: [
            if (Platform.isAndroid)
              ActionTile(title: 'Caméra', subtitle: 'Détection des bords, redressement automatique, multipage', tag: 'AUTO', onTap: () => _camera(context)),
            ActionTile(
              title: 'Scanner de l\'imprimante',
              subtitle: 'Multifonctions Wi-Fi compatibles AirScan / Mopria : vitre ou chargeur',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NetworkScanPage())),
            ),
            ActionTile(title: 'Importer des images', subtitle: 'Photos de documents à nettoyer et assembler en PDF', onTap: () => _import(context)),
          ]),
        ],
      );
}

/// Recherche et pilotage d'un scanner réseau eSCL.
class NetworkScanPage extends StatefulWidget {
  const NetworkScanPage({super.key});
  @override
  State<NetworkScanPage> createState() => _NetworkScanPageState();
}

class _NetworkScanPageState extends State<NetworkScanPage> {
  List<EsclScanner>? _found;
  EsclScanner? _sel;
  ScannerCaps? _caps;
  bool _adf = false, _color = true;
  int _dpi = 300;

  @override
  void initState() {
    super.initState();
    _discover();
  }

  Future<void> _discover() async {
    setState(() => _found = null);
    final r = await EsclScanner.discover();
    if (mounted) setState(() => _found = r);
  }

  Future<void> _select(EsclScanner s) async {
    final caps = await busy(context, 'Connexion au scanner…', s.capabilities);
    if (caps == null || !mounted) return;
    setState(() {
      _sel = s;
      _caps = caps;
      _adf = caps.adf && !caps.platen;
    });
  }

  Future<void> _manual() async {
    final ip = await askText(context, title: 'Adresse IP du scanner', label: 'ex. 192.168.1.42', ok: 'Se connecter');
    if (ip == null || ip.isEmpty) return;
    final parts = ip.split(':');
    await _select(EsclScanner(name: 'Scanner $ip', host: parts.first, port: parts.length > 1 ? int.tryParse(parts[1]) ?? 80 : 80));
  }

  Future<void> _scan() async {
    final s = _sel!;
    final pages = await busy(context, _adf ? 'Numérisation du chargeur…' : 'Numérisation en cours…', () => s.scan(adf: _adf, color: _color, dpi: _dpi));
    if (pages != null && mounted) ScanEditor.open(context, pages);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scanner de l\'imprimante')),
        body: PageFrame(
          title: _sel == null ? 'Choisir un scanner' : _caps!.model,
          lead: _sel == null ? 'L\'appareil et le scanner doivent être sur le même réseau Wi-Fi.' : '${_sel!.host}:${_sel!.port}',
          children: _sel == null ? _list() : _settings(),
        ),
      );

  List<Widget> _list() => [
        if (_found == null) const LinearProgressIndicator(color: PH.accent, backgroundColor: PH.navyDeep),
        if (_found != null && _found!.isEmpty) const Text('Aucun scanner détecté automatiquement. Saisissez son adresse IP (visible sur l\'écran ou la page réseau de l\'imprimante).'),
        ...?_found?.map((s) => ActionTile(title: s.name, subtitle: '${s.host}:${s.port}${s.tls ? ' · sécurisé' : ''}', onTap: () => _select(s))),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 12, children: [
          OutlinedButton(onPressed: _discover, child: const Text('Relancer la recherche')),
          OutlinedButton(onPressed: _manual, child: const Text('Saisir une adresse IP')),
        ]),
      ];

  List<Widget> _settings() => [
        if (_caps!.adf && _caps!.platen)
          Choice<bool>(label: 'Source', value: _adf, items: const {false: 'Vitre (1 page)', true: 'Chargeur (multipage)'}, onChanged: (v) => setState(() => _adf = v)),
        const SizedBox(height: 12),
        Choice<bool>(label: 'Couleur', value: _color, items: const {true: 'Couleur', false: 'Niveaux de gris'}, onChanged: (v) => setState(() => _color = v)),
        const SizedBox(height: 12),
        Choice<int>(label: 'Résolution', value: _dpi, items: const {150: '150 ppp · rapide', 300: '300 ppp · document', 600: '600 ppp · photo'}, onChanged: (v) => setState(() => _dpi = v)),
        const SizedBox(height: 24),
        Wrap(spacing: 12, runSpacing: 12, children: [
          FilledButton(onPressed: _scan, child: const Text('Numériser')),
          OutlinedButton(onPressed: () => setState(() => _sel = null), child: const Text('Autre scanner')),
        ]),
      ];
}

/// Éditeur de pages numérisées : filtres, rotation, suppression, puis PDF / impression / OCR.
class ScanEditor extends StatefulWidget {
  const ScanEditor({super.key, required this.pages});
  final List<Uint8List> pages;

  static Future<void> open(BuildContext c, List<Uint8List> pages) =>
      Navigator.of(c).push(MaterialPageRoute(builder: (_) => ScanEditor(pages: pages)));

  @override
  State<ScanEditor> createState() => _ScanEditorState();
}

class _Pg {
  _Pg(this.src) : view = src;
  final Uint8List src;
  Uint8List view;
  ImageFilter filter = ImageFilter.original;
  int turns = 0;
}

class _ScanEditorState extends State<ScanEditor> {
  late final List<_Pg> _pages = widget.pages.map(_Pg.new).toList();
  ImageFilter _all = ImageFilter.contraste;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyAll(_all));
  }

  Future<void> _refresh(_Pg pg) async {
    final src = pg.src, f = pg.filter, t = pg.turns;
    final out = await processImageAsync(src, filter: f, quarterTurns: t);
    if (mounted) setState(() => pg.view = out);
  }

  Future<void> _applyAll(ImageFilter f) async {
    setState(() => _all = f);
    await busy(context, 'Traitement des pages…', () async {
      for (final pg in _pages) {
        pg.filter = f;
        await _refresh(pg);
      }
    });
  }

  Future<Uint8List> _pdf() => PdfBuilder.fromImages(_pages.map((p) => p.view).toList());

  Future<void> _save() async {
    final name = await askText(context, title: 'Nom du document', initial: DocLibrary.instance.stamp('Scan'), ok: 'Enregistrer');
    if (name == null || name.isEmpty || !mounted) return;
    final f = await busy(context, 'Création du PDF…', () async => DocLibrary.instance.save(name, 'pdf', await _pdf()));
    if (f != null && mounted) toast(context, 'Enregistré dans Documents');
  }

  Future<void> _print() async {
    final pdf = await busy(context, 'Création du PDF…', _pdf);
    if (pdf != null && mounted) PrintSheet.open(context, pdf, DocLibrary.instance.stamp('Scan'));
  }

  Future<void> _ocr() async {
    final text = await busy(context, 'Reconnaissance du texte…', () async {
      final parts = <String>[];
      for (final p in _pages) {
        parts.add(await OcrService.recognizeBytes(p.view));
      }
      return parts.join('\n\n');
    });
    if (text != null && mounted) OcrResultPage.open(context, text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${_pages.length} page(s)')),
        body: Column(children: [
          Padding(
            padding: EdgeInsets.fromLTRB(gutter(context), 12, gutter(context), 4),
            child: Choice<ImageFilter>(label: 'Rendu de toutes les pages', value: _all, items: {for (final f in ImageFilter.values) f: f.label}, onChanged: _applyAll),
          ),
          Expanded(
            child: ReorderableListView.builder(
              padding: EdgeInsets.fromLTRB(gutter(context), 12, gutter(context), 12),
              itemCount: _pages.length,
              onReorder: (a, b) => setState(() {
                if (b > a) b--;
                _pages.insert(b, _pages.removeAt(a));
              }),
              itemBuilder: (_, i) {
                final pg = _pages[i];
                return Container(
                  key: ObjectKey(pg),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: PH.navyDeep, border: Border.all(color: PH.navyLine), borderRadius: BorderRadius.circular(8)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Image.memory(pg.view, width: 110, height: 150, fit: BoxFit.contain, gaplessPlayback: true),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Page ${i + 1}', style: const TextStyle(color: PH.white, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(pg.filter.label, style: const TextStyle(color: PH.mute, fontSize: 13)),
                        const SizedBox(height: 8),
                        Wrap(spacing: 4, children: [
                          TextButton(onPressed: () { pg.turns++; _refresh(pg); }, child: const Text('Pivoter')),
                          TextButton(
                            onPressed: () {
                              pg.filter = ImageFilter.values[(pg.filter.index + 1) % ImageFilter.values.length];
                              _refresh(pg);
                            },
                            child: const Text('Filtre suivant'),
                          ),
                          TextButton(
                            onPressed: _pages.length == 1 ? null : () => setState(() => _pages.removeAt(i)),
                            style: TextButton.styleFrom(foregroundColor: PH.danger),
                            child: const Text('Retirer'),
                          ),
                        ]),
                      ]),
                    ),
                  ]),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: PH.navyLine))),
            child: SafeArea(
              top: false,
              child: Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                FilledButton(onPressed: _save, child: const Text('Enregistrer en PDF')),
                OutlinedButton(onPressed: _print, child: const Text('Imprimer')),
                OutlinedButton(onPressed: _ocr, child: const Text('Extraire le texte')),
              ]),
            ),
          ),
        ]),
      );
}
