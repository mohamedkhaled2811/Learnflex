import 'package:flutter/material.dart';

abstract final class FontConstants {
  static const primary = 'Outfit';
  static const arabicFallback = 'NotoNaskhArabic';
}

abstract final class AppText {
  /// Outfit has no Arabic letters, so they fall back to Naskh; Latin words inside stay in Outfit.
  static const arabic = TextStyle(
    fontFamily: FontConstants.primary,
    fontFamilyFallback: [FontConstants.arabicFallback],
  );
}
