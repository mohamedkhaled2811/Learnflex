import 'package:flutter/material.dart';

abstract final class FontConstants {
  static const primary = 'Outfit';
  static const arabicFallback = 'NotoNaskhArabic';
  static const mono = 'monospace';
}

/// Font sizes. A size serves several roles, so the names stay numeric.
abstract final class AppFontSize {
  static const s8_5 = 8.5;
  static const s11 = 11.0;
  static const s11_5 = 11.5;
  static const s12 = 12.0;
  static const s12_5 = 12.5;
  static const s13 = 13.0;
  static const s13_5 = 13.5;
  static const s14 = 14.0;
  static const s14_5 = 14.5;
  static const s15 = 15.0;
  static const s16 = 16.0;
  static const s17 = 17.0;
  static const s18 = 18.0;
  static const s20 = 20.0;
  static const s22 = 22.0;
  static const s23 = 23.0;
  static const s24 = 24.0;
  static const s30 = 30.0;
  static const s32 = 32.0;
}

/// Line-height multipliers for multi-line text.
abstract final class AppLineHeight {
  /// The subtitles and their second line.
  static const tight = 1.3;
  static const base = 1.4;
  static const relaxed = 1.5;
  static const loose = 1.55;
}

/// Letter spacing of the small uppercase labels.
abstract final class AppLetterSpacing {
  /// A card's type or a word's status tag.
  static const tag = .6;

  /// The level pill on a profile tile.
  static const level = .7;

  /// The section eyebrow.
  static const eyebrow = 1.4;
}

abstract final class AppText {
  /// Outfit has no Arabic letters, so they fall back to Naskh; Latin words inside stay in Outfit.
  static const arabic = TextStyle(
    fontFamily: FontConstants.primary,
    fontFamilyFallback: [FontConstants.arabicFallback],
  );
}
