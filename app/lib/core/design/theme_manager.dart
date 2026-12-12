import 'package:flutter/material.dart';

import 'color_manager.dart';
import 'font_manager.dart';

ThemeData cinemaGlassTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: FontConstants.primary,
    scaffoldBackgroundColor: ColorManager.bg,
    colorScheme: ColorScheme.dark(
      primary: ColorManager.accent,
      onPrimary: ColorManager.white,
      secondary: ColorManager.accentSoft,
      surface: ColorManager.glass,
      onSurface: ColorManager.text,
    ),
  );
  return base.copyWith(
    // The accent itself is too dark to read as text on the dark surfaces, so
    // the plain buttons take the softer tone; a button's own style still wins.
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: ColorManager.accentSoft),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(foregroundColor: ColorManager.accentSoft),
    ),
    // Menus and dropdowns get no backdrop blur, so the 62% glass fill would let the video show through.
    popupMenuTheme: const PopupMenuThemeData(color: ColorManager.menuSurface),
    canvasColor: ColorManager.menuSurface,
    textTheme: base.textTheme.apply(
      bodyColor: ColorManager.text,
      displayColor: ColorManager.text,
    ),
  );
}
