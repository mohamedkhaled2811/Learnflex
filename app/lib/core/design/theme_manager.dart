import 'package:flutter/material.dart';

import 'color_manager.dart';
import 'typography_manager.dart';

ThemeData cinemaGlassTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    fontFamily: FontConstants.primary,
    scaffoldBackgroundColor: ColorManager.bg,
    colorScheme: const ColorScheme.dark(
      primary: ColorManager.accent,
      secondary: ColorManager.accentSoft,
      surface: ColorManager.glass,
      onSurface: ColorManager.text,
    ),
  );
  return base.copyWith(
    // Menus and dropdowns get no backdrop blur, so the 62% glass fill would let the video show through.
    popupMenuTheme: const PopupMenuThemeData(color: ColorManager.menuSurface),
    canvasColor: ColorManager.menuSurface,
    textTheme: base.textTheme.apply(
      bodyColor: ColorManager.text,
      displayColor: ColorManager.text,
    ),
  );
}
