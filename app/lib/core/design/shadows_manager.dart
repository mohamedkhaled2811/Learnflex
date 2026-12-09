import 'package:flutter/material.dart';

import 'color_manager.dart';
import 'values_manager.dart';

/// The app's shadows. A widget asks for one by name instead of building a
/// `BoxShadow` of its own, so the lift under a hovered thumbnail and the lift
/// under an open menu fall the same way.
///
/// The colour stays a `ColorManager` token; what is decided here is how far the
/// shadow falls, how far it blurs, and how far it spreads.
abstract final class AppShadows {
  /// The drop shadow of a lifted surface: a thumbnail under the pointer, a menu
  /// open over the page.
  static const lift = BoxShadow(
    color: ColorManager.liftShadow,
    offset: Offset(0, AppScale.s18),
    blurRadius: AppScale.s40,
  );

  /// The hairline that separates a lifted thumbnail from the grid behind it.
  static const liftOutline = BoxShadow(
    color: ColorManager.thumbOutline,
    spreadRadius: AppScale.s1,
  );

  /// The ring that shows which thumbnail the keyboard is on.
  static BoxShadow get focusRing =>
      BoxShadow(color: ColorManager.accentSoft, spreadRadius: AppScale.s2);

  /// The shadow that holds text off the picture: a subtitle, a caption.
  static const onPicture = Shadow(blurRadius: AppScale.s6);
}
