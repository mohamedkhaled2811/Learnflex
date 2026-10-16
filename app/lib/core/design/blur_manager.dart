import 'dart:ui';

import 'values_manager.dart';

/// The app's blurs. A widget asks for one by name instead of choosing a sigma
/// of its own, so the frost behind a panel and the frost behind a profile tile
/// are the same depth, and a change here reaches both.
///
/// A blur's colour, where it has one, is not here: this manager owns the sigma
/// and the filter it builds, the way `AppShadows` owns a shadow's fall and lets
/// `ColorManager` keep its colour.
abstract final class AppBlur {
  /// The frost behind a glass surface: a panel, a profile tile.
  static const panelSigma = AppScale.s22;

  /// How far subtitle text is smudged during listening practice.
  static const subtitleSigma = AppScale.s9;

  /// The soft glow painted behind the timeline knob.
  static const glowSigma = AppScale.s6;

  /// The filter behind a glass surface, at [panelSigma].
  static final panel = ImageFilter.blur(
    sigmaX: panelSigma,
    sigmaY: panelSigma,
  );

  /// The filter that hides subtitle text, at [subtitleSigma].
  static final subtitle = ImageFilter.blur(
    sigmaX: subtitleSigma,
    sigmaY: subtitleSigma,
  );

  /// The painted glow behind a knob, at [glowSigma].
  static const glow = MaskFilter.blur(BlurStyle.normal, glowSigma);
}
