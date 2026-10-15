import 'package:flutter/material.dart';

/// The families the app draws with.
abstract final class FontConstants {
  static const primary = 'Outfit';
  static const arabicFallback = 'NotoNaskhArabic';
  static const mono = 'monospace';
}

/// The weights the app uses. A text style takes its weight from here.
abstract final class FontWeightManager {
  static const light = FontWeight.w300;
  static const regular = FontWeight.w400;
  static const medium = FontWeight.w500;
  static const semiBold = FontWeight.w600;
  static const bold = FontWeight.w700;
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
  static const s28 = 28.0;
  static const s30 = 30.0;
  static const s32 = 32.0;
  static const s44 = 44.0;
  static const s72 = 72.0;
}

/// Line-height multipliers for multi-line text.
abstract final class AppLineHeight {
  /// A headline that keeps the leading of a single line.
  static const single = 1.0;

  /// A display headline: its lines sit close, but not touching.
  static const display = 1.1;

  /// The subtitles and their second line.
  static const tight = 1.3;
  static const base = 1.4;
  static const relaxed = 1.5;
  static const loose = 1.55;
}

/// Letter spacing: a length for the labels, a ratio for display type.
abstract final class AppLetterSpacing {
  /// Display type, tracked inwards in proportion to its own size. It is a
  /// ratio, not a length: multiply it by the font size.
  static const display = -.02;

  /// A card's type or a word's status tag.
  static const tag = .6;

  /// The level pill on a profile tile.
  static const level = .7;

  /// The section eyebrow.
  static const eyebrow = 1.4;
}
