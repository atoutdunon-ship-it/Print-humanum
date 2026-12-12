import 'package:flutter/material.dart';

/// Charte Print Humanum : noir / bleu Navy / blanc. Aucun doré, aucune icône.
/// Contrastes : texte blanc sur noir ou navy (> 12:1), accent #8FB0FF sur noir (> 9:1).
abstract final class PH {
  static const black = Color(0xFF000000);
  static const ink = Color(0xFF070B14);
  static const navy = Color(0xFF0A1F44);
  static const navyDeep = Color(0xFF06142E);
  static const navyLine = Color(0xFF1C3666);
  static const accent = Color(0xFF8FB0FF);
  static const white = Color(0xFFFFFFFF);
  static const mute = Color(0xFFC9D3E6); // 13:1 sur noir
  static const danger = Color(0xFFFF9A9A);

  static ThemeData theme() {
    const scheme = ColorScheme.dark(
      primary: white,
      onPrimary: navy,
      secondary: accent,
      onSecondary: black,
      surface: ink,
      onSurface: white,
      error: danger,
      onError: black,
      outline: navyLine,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: black, fontFamily: 'Inter');
    final t = base.textTheme.apply(bodyColor: white, displayColor: white);
    return base.copyWith(
      textTheme: t.copyWith(
        headlineMedium: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
        titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.2),
        titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        bodyMedium: t.bodyMedium?.copyWith(color: mute, height: 1.45),
        labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.6),
      ),
      appBarTheme: const AppBarTheme(backgroundColor: black, foregroundColor: white, elevation: 0, centerTitle: false),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: white,
          foregroundColor: navy,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: white,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: navyLine, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: accent, minimumSize: const Size(48, 48))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: navyDeep,
        labelStyle: const TextStyle(color: mute),
        hintStyle: const TextStyle(color: mute),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: navyLine)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: navyLine)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: accent, width: 1.5)),
      ),
      dividerTheme: const DividerThemeData(color: navyLine, thickness: 1, space: 1),
      snackBarTheme: const SnackBarThemeData(backgroundColor: navy, contentTextStyle: TextStyle(color: white), behavior: SnackBarBehavior.floating),
      dialogTheme: const DialogThemeData(backgroundColor: ink),
      popupMenuTheme: const PopupMenuThemeData(color: navyDeep, textStyle: TextStyle(color: white)),
    );
  }
}
