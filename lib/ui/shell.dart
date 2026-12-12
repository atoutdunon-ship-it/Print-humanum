import 'package:flutter/material.dart';

import '../theme.dart';
import 'library_page.dart';
import 'print_page.dart';
import 'scan_page.dart';
import 'templates_page.dart';
import 'tools_page.dart';

/// Navigation 100 % typographique : rail latéral sur bureau, barre basse sur mobile.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;
  static const _labels = ['Imprimer', 'Scanner', 'Outils', 'Modèles', 'Documents'];

  Widget _page(int i) => switch (i) {
        0 => const PrintPage(),
        1 => const ScanPage(),
        2 => const ToolsPage(),
        3 => const TemplatesPage(),
        _ => LibraryPage(key: UniqueKey()), // rechargée à chaque visite
      };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final body = AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: KeyedSubtree(key: ValueKey(_i), child: _page(_i)));
    if (wide) {
      return Scaffold(
        body: Row(children: [
          Container(
            width: 260,
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [PH.navy, PH.navyDeep]),
              border: Border(right: BorderSide(color: PH.navyLine)),
            ),
            child: SafeArea(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.fromLTRB(28, 32, 28, 40), child: Brand()),
                for (var i = 0; i < _labels.length; i++) _RailItem(label: _labels[i], selected: i == _i, onTap: () => setState(() => _i = i)),
                const Spacer(),
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Text('HUMANUM CONSEILS & FORMATION', style: TextStyle(color: PH.mute, fontSize: 10.5, letterSpacing: 1.4, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(
      appBar: AppBar(toolbarHeight: 64, title: const Brand(compact: true)),
      body: body,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: PH.black, border: Border(top: BorderSide(color: PH.navyLine))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                for (var i = 0; i < _labels.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _i = i),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        FittedBox(
                          child: Text(_labels[i],
                              style: TextStyle(
                                color: i == _i ? PH.white : PH.mute,
                                fontWeight: i == _i ? FontWeight.w700 : FontWeight.w500,
                                fontSize: 13,
                              )),
                        ),
                        const SizedBox(height: 6),
                        AnimatedContainer(duration: const Duration(milliseconds: 180), height: 2, width: i == _i ? 28 : 0, color: PH.accent),
                      ]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF12305F) : null,
            border: Border(left: BorderSide(color: selected ? PH.accent : const Color(0x00000000), width: 3)),
          ),
          alignment: Alignment.centerLeft,
          child: Text(label, style: TextStyle(color: selected ? PH.white : PH.mute, fontSize: 15, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, letterSpacing: 0.2)),
        ),
      );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(borderRadius: BorderRadius.circular(compact ? 8 : 10), child: Image.asset('assets/logo/print-humanum-256.png', width: compact ? 34 : 44, height: compact ? 34 : 44)),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('PRINT', style: TextStyle(color: PH.white, fontSize: compact ? 15 : 18, fontWeight: FontWeight.w700, letterSpacing: 3, height: 1)),
          const SizedBox(height: 3),
          Text('HUMANUM', style: TextStyle(color: PH.accent, fontSize: compact ? 11 : 12.5, fontWeight: FontWeight.w600, letterSpacing: 4.2, height: 1)),
        ]),
      ]);
}
