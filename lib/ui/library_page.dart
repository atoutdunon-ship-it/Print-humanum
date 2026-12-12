import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../core/convert_service.dart';
import '../core/library.dart';
import '../theme.dart';
import 'print_sheet.dart';
import 'tools_page.dart';
import 'widgets.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late Future<List<File>> _files = DocLibrary.instance.list();
  void _reload() => setState(() => _files = DocLibrary.instance.list());

  String _kind(String path) => const {
        DocKind.pdf: 'PDF',
        DocKind.image: 'IMAGE',
        DocKind.text: 'TEXTE',
        DocKind.word: 'WORD',
        DocKind.other: 'FICHIER',
      }[kindOf(path)]!;

  String _size(int b) => b > 1 << 20 ? '${(b / (1 << 20)).toStringAsFixed(1)} Mo' : '${(b / 1024).ceil()} Ko';

  Future<void> _open(File f) async {
    final pdf = await busy(context, 'Ouverture…', () => ConvertService.fileToPdf(f));
    if (pdf != null && mounted) {
      await PrintSheet.open(context, pdf, p.basenameWithoutExtension(f.path), saved: kindOf(f.path) == DocKind.pdf ? f : null);
      _reload();
    }
  }

  Future<void> _menu(File f, String action) async {
    switch (action) {
      case 'open':
        await _open(f);
      case 'ocr':
        await ToolsPage.ocrFile(context, f);
      case 'share':
        await Share.shareXFiles([XFile(f.path)]);
      case 'rename':
        final n = await askText(context, title: 'Renommer', initial: p.basenameWithoutExtension(f.path), ok: 'Renommer');
        if (n != null && n.isNotEmpty) {
          await DocLibrary.instance.rename(f, n);
          _reload();
        }
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Supprimer ce document ?'),
            content: Text(p.basename(f.path)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
            ],
          ),
        );
        if (ok == true) {
          await f.delete();
          _reload();
        }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<File>>(
        future: _files,
        builder: (c, s) => RefreshIndicator(
          onRefresh: () async => _reload(),
          color: PH.accent,
          child: PageFrame(
            title: 'Documents',
            lead: 'Scans, conversions et modèles enregistrés sur cet appareil.',
            children: [
              if (!s.hasData) const LinearProgressIndicator(color: PH.accent, backgroundColor: PH.navyDeep),
              if (s.hasData && s.data!.isEmpty) const Text('Aucun document pour le moment. Vos scans et conversions apparaîtront ici.'),
              ...?s.data?.map((f) {
                final st = f.statSync();
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(color: PH.navyDeep, border: Border.all(color: PH.navyLine), borderRadius: BorderRadius.circular(8)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                    onTap: () => _open(f),
                    title: Text(p.basenameWithoutExtension(f.path), style: const TextStyle(color: PH.white, fontWeight: FontWeight.w600)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('${_kind(f.path)}  ·  ${_size(st.size)}  ·  ${DateFormat('d MMM yyyy, HH:mm', 'fr_FR').format(st.modified)}',
                          style: const TextStyle(color: PH.mute, fontSize: 12.5)),
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Actions',
                      onSelected: (a) => _menu(f, a),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'open', child: Text('Ouvrir et imprimer')),
                        if (kindOf(f.path) == DocKind.pdf || kindOf(f.path) == DocKind.image) const PopupMenuItem(value: 'ocr', child: Text('Extraire le texte')),
                        const PopupMenuItem(value: 'share', child: Text('Partager')),
                        const PopupMenuItem(value: 'rename', child: Text('Renommer')),
                        const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                      ],
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Text('Actions', style: TextStyle(color: PH.accent, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      );
}
