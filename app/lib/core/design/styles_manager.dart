import 'package:flutter/material.dart';

import 'color_manager.dart';
import 'font_manager.dart';

/// The app's text styles. A widget shows text with one of these instead of with
/// a size and a weight of its own.
///
/// A weight builder sets a weight, and a size and a colour when it is given
/// them; anything it is not given stays whatever the text around it uses.
abstract final class AppTextStyles {
  /// The quiet weight: the title of an empty screen, a large number.
  static TextStyle light({double? size, Color? color}) => TextStyle(
    fontSize: size,
    color: color,
    fontWeight: FontWeightManager.light,
  );

  /// Prose: a sentence, the value in a field.
  static TextStyle regular({double? size, Color? color}) => TextStyle(
    fontSize: size,
    color: color,
    fontWeight: FontWeightManager.regular,
  );

  /// A control's own label.
  static TextStyle medium({double? size, Color? color}) => TextStyle(
    fontSize: size,
    color: color,
    fontWeight: FontWeightManager.medium,
  );

  /// A heading: the word being learned, the title of a screen or a dialog, a
  /// term inside a sentence.
  static TextStyle semiBold({double? size, Color? color}) => TextStyle(
    fontSize: size,
    color: color,
    fontWeight: FontWeightManager.semiBold,
  );

  /// A number the eye looks for: a frame step, the count on a marker.
  static TextStyle bold({double? size, Color? color}) => TextStyle(
    fontSize: size,
    color: color,
    fontWeight: FontWeightManager.bold,
  );

  /// A size, and the weight the text around it uses.
  static TextStyle sized(double size, {Color? color, double? height}) =>
      TextStyle(fontSize: size, color: color, height: height);

  /// Supporting text that keeps the size around it: a line under a name.
  static const muted = TextStyle(color: ColorManager.muted);

  /// Supporting text at [size]: an IPA, a date, a count, a hint.
  static TextStyle mutedAt(double size) =>
      TextStyle(fontSize: size, color: ColorManager.muted);

  /// Numbers that must not shift as they change.
  static TextStyle readout({
    required double size,
    Color color = ColorManager.muted,
  }) => TextStyle(
    fontSize: size,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// A message that reports a failure.
  static const error = TextStyle(color: ColorManager.error);

  /// A translation: a sentence shown in the language the learner reads.
  static const italic = TextStyle(fontStyle: FontStyle.italic);

  /// Text drawn over the picture: white at [size], with the shadow that holds
  /// it off the video. The shadow's sigma moves to the blur manager with
  /// ARCH-059.
  static TextStyle onPicture({
    double? size,
    Color color = ColorManager.white,
  }) => TextStyle(
    fontSize: size,
    color: color,
    shadows: const [Shadow(blurRadius: 6)],
  );

  /// The tag on a card or a word: its type or its status.
  static const tag = TextStyle(
    fontSize: AppFontSize.s11,
    fontWeight: FontWeightManager.semiBold,
    letterSpacing: AppLetterSpacing.tag,
  );

  /// The uppercase label of a section.
  static const eyebrow = TextStyle(
    fontSize: AppFontSize.s12,
    fontWeight: FontWeightManager.semiBold,
    letterSpacing: AppLetterSpacing.eyebrow,
    color: ColorManager.accentSoft,
  );

  /// The level pill on a profile tile.
  static const levelTag = TextStyle(
    fontSize: AppFontSize.s11_5,
    fontWeight: FontWeightManager.semiBold,
    letterSpacing: AppLetterSpacing.level,
    color: ColorManager.accentSoft,
  );

  /// A fixed-width label: a path, a command.
  static const mono = TextStyle(fontFamily: FontConstants.mono);

  /// Outfit has no Arabic letters, so they fall back to Naskh; Latin words
  /// inside stay in Outfit.
  static const arabic = TextStyle(
    fontFamily: FontConstants.primary,
    fontFamilyFallback: [FontConstants.arabicFallback],
  );
}
