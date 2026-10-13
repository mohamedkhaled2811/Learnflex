import 'package:flutter/material.dart';

/// Cinema Glass tokens (docs/DECISIONS.md).
abstract final class Tokens {
  static const bg = Color(0xFF050608);
  static const glass = Color.fromRGBO(22, 24, 32, .62);
  static const glassBorder = Color.fromRGBO(255, 255, 255, .09);
  static const glassBlur = 22.0;
  static const text = Color(0xFFE6E8EF);
  static const muted = Color(0xFFA3A8B8);
  static const accent = Color(0xFF5865F2);
  static const accentSoft = Color(0xFF8C95FF);
  static const progress = Color(0xFF66C0F4);
  static const translation = Color(0xFF9FD8FF);
  static const expression = Color(0xFFF0B232);
  static const again = Color(0xFFF2555A); // review grades and the known status
  static const good = Color(0xFF3BA55C);

  static const panelWidth = 420.0;
  static const panelRadius = 26.0;
  static const inset = 24.0;

  // Outfit has no Arabic letters, so they fall back to Naskh; Latin words inside stay in Outfit.
  static const arabic = TextStyle(
    fontFamily: 'Outfit',
    fontFamilyFallback: ['NotoNaskhArabic'],
  );
}

const _menu = Color(0xFF16181F);

ThemeData cinemaGlassTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Outfit',
    scaffoldBackgroundColor: Tokens.bg,
    colorScheme: const ColorScheme.dark(
      primary: Tokens.accent,
      secondary: Tokens.accentSoft,
      surface: Tokens.glass,
      onSurface: Tokens.text,
    ),
  );
  return base.copyWith(
    // Menus and dropdowns get no backdrop blur, so the 62% glass fill would let the video show through.
    popupMenuTheme: const PopupMenuThemeData(color: _menu),
    canvasColor: _menu,
    textTheme: base.textTheme.apply(
      bodyColor: Tokens.text,
      displayColor: Tokens.text,
    ),
  );
}
