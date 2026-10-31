import 'package:flutter/material.dart';

/// Colour tokens from DESIGN.md, plus a matching dark set.
@immutable
class AppPalette {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.ink,
    required this.onInk,
    required this.record,
  });

  final Color bg;
  final Color surface;
  final Color border;
  final Color text;
  final Color textSecondary;

  /// Decorative / disabled only. Fails 4.5:1 as body text.
  final Color textMuted;
  final Color ink;
  final Color onInk;
  final Color record;

  static const light = AppPalette(
    bg: Color(0xFFFAFAFA),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE5E5E5),
    text: Color(0xFF171717),
    textSecondary: Color(0xFF737373),
    textMuted: Color(0xFFA3A3A3),
    ink: Color(0xFF171717),
    onInk: Color(0xFFFFFFFF),
    record: Color(0xFFDC2626),
  );

  static const dark = AppPalette(
    bg: Color(0xFF0A0A0A),
    surface: Color(0xFF171717),
    border: Color(0xFF262626),
    text: Color(0xFFF5F5F5),
    textSecondary: Color(0xFFA3A3A3),
    textMuted: Color(0xFF737373),
    ink: Color(0xFFF5F5F5),
    onInk: Color(0xFF0A0A0A),
    record: Color(0xFFEF4444),
  );

  static AppPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

class AppStyles {
  AppStyles._();

  static const fontFamily = 'Cairo';
  static const tabular = [FontFeature.tabularFigures()];

  static ThemeData get lightTheme => _build(Brightness.light, AppPalette.light);
  static ThemeData get darkTheme => _build(Brightness.dark, AppPalette.dark);

  static ThemeData _build(Brightness brightness, AppPalette p) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: p.bg,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: p.ink,
        onPrimary: p.onInk,
        secondary: p.record,
        onSecondary: Colors.white,
        error: p.record,
        onError: Colors.white,
        surface: p.surface,
        onSurface: p.text,
        outline: p.border,
      ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerColor: p.border,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.ink,
        selectionColor: p.ink.withValues(alpha: 0.15),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.textSecondary,
          minimumSize: const Size(44, 44),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
