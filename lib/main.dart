import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'theme.dart';
import 'ui/shell.dart';

/// Print Humanum — nom de code du module : « Print Humanum ».
/// Impression, scan, OCR, conversion et modèles imprimables · Android, Windows, macOS.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'fr_FR';
  await initializeDateFormatting('fr_FR');
  runApp(const PrintHumanumApp());
}

class PrintHumanumApp extends StatelessWidget {
  const PrintHumanumApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Print Humanum',
        debugShowCheckedModeBanner: false,
        theme: PH.theme(),
        darkTheme: PH.theme(),
        themeMode: ThemeMode.dark,
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Shell(),
      );
}
