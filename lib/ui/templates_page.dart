import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/templates.dart';
import 'print_sheet.dart';
import 'widgets.dart';

class TemplatesPage extends StatelessWidget {
  const TemplatesPage({super.key});

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Modèles',
        lead: 'Modèles vectoriels prêts à imprimer, personnalisables en quelques secondes.',
        children: [
          TileGrid(
            children: PrintTemplate.values
                .map((t) => ActionTile(
                      title: t.title,
                      subtitle: t.subtitle,
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TemplateEditor(template: t))),
                    ))
                .toList(),
          ),
        ],
      );
}

class TemplateEditor extends StatefulWidget {
  const TemplateEditor({super.key, required this.template});
  final PrintTemplate template;
  @override
  State<TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends State<TemplateEditor> {
  final _o = TemplateOptions();
  final _title = TextEditingController();
  final _text = TextEditingController();

  bool get _simple => !widget.template.needsText && !widget.template.needsMonth && widget.template != PrintTemplate.semaine;

  @override
  void initState() {
    super.initState();
    if (_simple) {
      // Modèles sans paramètre : aperçu direct.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final nav = Navigator.of(context);
        final pdf = await buildTemplate(widget.template, _o);
        if (!mounted) return;
        nav.pushReplacement(MaterialPageRoute(builder: (_) => PrintSheet(pdf: pdf, name: widget.template.title)));
      });
    }
  }

  Future<void> _open() async {
    _o
      ..title = _title.text
      ..text = _text.text;
    final Uint8List? pdf = await busy(context, 'Génération du modèle…', () => buildTemplate(widget.template, _o));
    if (pdf != null && mounted) PrintSheet.open(context, pdf, widget.template.title);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.template;
    final now = DateTime.now();
    final months = {for (var i = 0; i < 13; i++) DateTime(now.year, now.month + i): DateFormat('MMMM yyyy', 'fr_FR').format(DateTime(now.year, now.month + i))};
    if (_simple) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: Text(t.title)),
      body: PageFrame(title: 'Personnaliser', lead: t.subtitle, children: [
        if (t.needsMonth)
          Choice<DateTime>(
            label: 'Mois',
            value: DateTime(_o.month.year, _o.month.month),
            items: months,
            onChanged: (v) => setState(() => _o.month = v),
          ),
        if (!t.needsMonth) ...[
          TextField(
            controller: _title,
            decoration: InputDecoration(labelText: t == PrintTemplate.carte ? 'Message du recto' : (t == PrintTemplate.etiquettes ? 'Texte de l\'étiquette' : 'Titre')),
          ),
          const SizedBox(height: 12),
        ],
        if (t == PrintTemplate.taches || t == PrintTemplate.carte)
          TextField(
            controller: _text,
            minLines: 5,
            maxLines: 14,
            decoration: InputDecoration(
              labelText: t == PrintTemplate.taches ? 'Tâches (une par ligne, facultatif)' : 'Message intérieur',
              alignLabelWithHint: true,
            ),
          ),
        const SizedBox(height: 24),
        Align(alignment: Alignment.centerLeft, child: FilledButton(onPressed: _open, child: const Text('Aperçu avant impression'))),
      ]),
    );
  }
}
