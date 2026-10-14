import 'package:flutter/material.dart';

import 'color_manager.dart';

/// The gradients the app paints, each with its colours and the geometry that
/// places them. A widget asks for one by name instead of building it.
///
/// The numbers here are alignments, radii and stops: they mean something only
/// inside the gradient they belong to, which is why they live here and not in
/// `AppScale`.
abstract final class AppGradients {
  /// The indigo glow at the top left of a full-screen view.
  static const backdropIndigo = RadialGradient(
    center: Alignment(-0.6, -1.2),
    radius: 1.2,
    colors: [ColorManager.backdropIndigo, ColorManager.backdropIndigoFade],
    stops: [0, .6],
  );

  /// The plum glow at the bottom right of a full-screen view.
  static const backdropPlum = RadialGradient(
    center: Alignment(1.2, 1.4),
    radius: 1.0,
    colors: [ColorManager.backdropPlum, ColorManager.backdropPlumFade],
    stops: [0, .55],
  );

  /// The fill of a clip whose file has moved or cannot play.
  static const clipPlaceholder = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      ColorManager.clipPlaceholderStart,
      ColorManager.clipPlaceholderEnd,
    ],
  );
}
