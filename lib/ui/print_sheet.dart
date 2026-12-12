import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../core/library.dart';
import '../core/print_service.dart';
import '../theme.dart';
import 'widgets.dart';

/// Écran commun d'aperçu et de sortie : imprimer, impression directe, enregistrer, partager.
class PrintSheet extends StatefulWidget {
  const PrintSheet({super.key, required this.pdf, required this.name, this.alreadySaved});
  final Uint8List pdf;
  final String name;
  final File? alreadySaved;

  static Future<void> open(BuildContext context, Uint8List pdf, String name, {File? saved}) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => PrintSheet(pdf: pdf, name: name, alreadySaved: saved)));

  @override
  State<PrintSheet> createState() => _PrintSheetState();
}

class _PrintSheetState extends State<PrintSheet> {
  static Printer? _lastPrinter; // mémorisée pour la session
  File? _saved;

  @override
  void initState() {
    super.initState();
    _saved = widget.alreadySaved;
  }

  Future<void> _print() async {
    final ok = await PrintService.printWithDialog(widget.pdf, name: widget.name);
    if (mounted && ok) toast(context, 'Impression envoyée');
  }

  Future<void> _direct() async {
    final p = _lastPrinter ?? await PrintService.pickPrinter(context);
    if (p == null) return;
    _lastPrinter = p;
    final ok = await PrintService.printDirect(p, widget.pdf, name: widget.name);
    if (mounted) toast(context, ok ? 'Envoyé à ${p.name}' : 'Échec d\'impression sur ${p.name}');
    setState(() {});
  }

  Future<File> _ensureSaved() async => _saved ??= await DocLibrary.instance.save(widget.name, 'pdf', widget.pdf);

  Future<void> _save() async {
    final f = await _ensureSaved();
    if (mounted) toast(context, 'Enregistré dans Documents : ${f.uri.pathSegments.last}');
    setState(() {});
  }

  Future<void> _share() async {
    final f = await _ensureSaved();
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')], subject: widget.name);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final actions = <Widget>[
      FilledButton(onPressed: _print, child: const Text('Imprimer')),
      if (PrintService.canListPrinters)
        OutlinedButton(onPressed: _direct, child: Text(_lastPrinter == null ? 'Impression directe' : 'Directe : ${_lastPrinter!.name}')),
      if (PrintService.canListPrinters && _lastPrinter != null)
        TextButton(onPressed: () => setState(() => _lastPrinter = null), child: const Text('Changer d\'imprimante')),
      OutlinedButton(onPressed: _saved == null ? _save : null, child: Text(_saved == null ? 'Enregistrer' : 'Enregistré')),
      OutlinedButton(onPressed: _share, child: const Text('Partager')),
    ];
    final preview = Container(
      color: PH.ink,
      child: PdfPreview(
        build: (_) async => widget.pdf,
        useActions: false,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        allowPrinting: false,
        allowSharing: false,
        initialPageFormat: PdfPageFormat.a4,
        pdfFileName: '${widget.name}.pdf',
        scrollViewDecoration: const BoxDecoration(color: PH.ink),
        pdfPreviewPageDecoration: const BoxDecoration(color: PH.white, boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 6))]),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.name, overflow: TextOverflow.ellipsis)),
      body: wide
          ? Row(children: [
              Expanded(child: preview),
              Container(
                width: 320,
                padding: const EdgeInsets.all(28),
                decoration: const BoxDecoration(border: Border(left: BorderSide(color: PH.navyLine))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SectionLabel('Sortie'),
                  ...actions.expand((w) => [w, const SizedBox(height: 12)]),
                  const Spacer(),
                  const Text('Copies, recto-verso, bac et qualité se règlent dans la fenêtre d\'impression du système.',
                      style: TextStyle(color: PH.mute, fontSize: 12.5, height: 1.4)),
                ]),
              ),
            ])
          : Column(children: [
              Expanded(child: preview),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                decoration: const BoxDecoration(color: PH.black, border: Border(top: BorderSide(color: PH.navyLine))),
                child: SafeArea(top: false, child: Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: actions)),
              ),
            ]),
    );
  }
}
