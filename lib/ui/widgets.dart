import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// Composants texte uniquement (charte : aucune icône dans l'application).

class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.title, this.lead, required this.children});
  final String title;
  final String? lead;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: EdgeInsets.fromLTRB(gutter(context), 28, gutter(context), 40),
      children: [
        Text(title, style: t.headlineMedium),
        if (lead != null) ...[const SizedBox(height: 8), Text(lead!, style: t.bodyMedium)],
        const SizedBox(height: 24),
        ...children,
      ],
    );
  }
}

double gutter(BuildContext c) => MediaQuery.sizeOf(c).width >= 900 ? 48 : 20;

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        child: Text(text.toUpperCase(), style: const TextStyle(color: PH.accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.6)),
      );
}

/// Tuile d'action : titre + description, bordure navy, accent latéral au survol.
class ActionTile extends StatefulWidget {
  const ActionTile({super.key, required this.title, required this.subtitle, required this.onTap, this.tag});
  final String title;
  final String subtitle;
  final String? tag;
  final VoidCallback? onTap;

  @override
  State<ActionTile> createState() => _ActionTileState();
}

class _ActionTileState extends State<ActionTile> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Material(
          color: _hover && enabled ? PH.navy : PH.navyDeep,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: _hover ? PH.accent : PH.navyLine)),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: widget.onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 76),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Row(children: [
                Container(width: 3, height: 40, color: enabled ? PH.accent : PH.navyLine),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(widget.title, style: TextStyle(color: enabled ? PH.white : PH.mute, fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(widget.subtitle, style: const TextStyle(color: PH.mute, fontSize: 13.5, height: 1.35)),
                  ]),
                ),
                if (widget.tag != null)
                  Container(
                    margin: const EdgeInsets.only(left: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(border: Border.all(color: PH.navyLine), borderRadius: BorderRadius.circular(4)),
                    child: Text(widget.tag!, style: const TextStyle(color: PH.accent, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grille responsive de tuiles.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, box) {
        final cols = box.maxWidth >= 1100 ? 3 : (box.maxWidth >= 700 ? 2 : 1);
        if (cols == 1) return Column(children: children);
        final w = (box.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(spacing: 12, children: children.map((e) => SizedBox(width: w, child: e)).toList());
      });
}

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(msg)));

/// Exécute une tâche longue avec voile de progression et gestion d'erreur homogène.
Future<T?> busy<T>(BuildContext context, String label, Future<T> Function() task) async {
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xCC000000),
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          decoration: BoxDecoration(color: PH.navyDeep, borderRadius: BorderRadius.circular(8), border: Border.all(color: PH.navyLine)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: PH.accent)),
            const SizedBox(width: 18),
            Text(label, style: const TextStyle(color: PH.white, fontSize: 15, decoration: TextDecoration.none, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    ),
  );
  try {
    final r = await task();
    nav.pop();
    return r;
  } catch (e) {
    nav.pop();
    if (context.mounted) toast(context, 'Erreur : ${e is StateError ? e.message : e}');
    return null;
  }
}

Future<List<File>> pickFiles({required List<String> ext, bool multiple = false}) async {
  final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ext, allowMultiple: multiple);
  if (r == null) return const [];
  return r.files.where((f) => f.path != null).map((f) => File(f.path!)).toList();
}

Future<List<Uint8List>> pickImages() async {
  final files = await pickFiles(ext: const ['jpg', 'jpeg', 'png', 'webp'], multiple: true);
  return Future.wait(files.map((f) => f.readAsBytes()));
}

Future<String?> askText(BuildContext context, {required String title, String label = '', String initial = '', String ok = 'Valider'}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SizedBox(width: 420, child: TextField(controller: ctrl, autofocus: true, decoration: InputDecoration(labelText: label))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: Text(ok)),
      ],
    ),
  );
}

class Choice<T> extends StatelessWidget {
  const Choice({super.key, required this.label, required this.value, required this.items, required this.onChanged});
  final String label;
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
        initialValue: value,
        dropdownColor: PH.navyDeep,
        decoration: InputDecoration(labelText: label),
        items: items.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      );
}
