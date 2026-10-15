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

/// Stretches a radial gradient into an ellipse whose radii are [rx] of the
/// width and [ry] of the height, around [center], as CSS `ellipse` does.
class EllipseTransform extends GradientTransform {
  const EllipseTransform(this.center, this.rx, this.ry);

  final Alignment center;
  final double rx;
  final double ry;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final c = center.withinRect(bounds);
    // A radius of 1 is the shortest side; scale it to the wanted radii.
    final r = bounds.shortestSide;
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(rx * bounds.width / r, ry * bounds.height / r, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

/// The library's gradients.
abstract final class LibraryGradients {
  /// The plum glow behind the hero, right of centre.
  static const heroGlow = RadialGradient(
    center: Alignment(.44, -.24),
    radius: 1,
    colors: [
      ColorManager.libraryPlum,
      ColorManager.libraryPlumDeep,
      ColorManager.libraryBase,
    ],
    stops: [0, .45, .85],
    transform: EllipseTransform(Alignment(.44, -.24), .6, .8),
  );

  /// Shades the hero from the left, where its text is.
  static const heroShadeLeft = LinearGradient(
    colors: [
      ColorManager.libraryShade,
      ColorManager.libraryShadeSoft,
      ColorManager.libraryBaseFade,
    ],
    stops: [0, .32, .62],
  );

  /// Fades the hero into the page at the bottom.
  static const heroShadeBottom = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: [ColorManager.libraryBase, ColorManager.libraryBaseFade],
    stops: [0, .38],
  );

  /// Shades the header at the top.
  static const heroShadeTop = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [ColorManager.libraryShadeTop, ColorManager.libraryBaseFade],
    stops: [0, .22],
  );

  /// The placeholder frame of the video at [index] in its folder: a glow at a
  /// height of 42%, across at a place that changes from video to video.
  static RadialGradient frame(int index) {
    const across = [.30, .65, .40, .72, .60, .45, .70, .50];
    final (glow, fade) =
        ColorManager.framePalette[index % ColorManager.framePalette.length];
    final x = across[index % across.length];
    final center = Alignment(x * 2 - 1, -.16);
    // CSS's default ellipse reaches the farthest corner.
    final rx = (x > .5 ? x : 1 - x) * 1.4142;
    return RadialGradient(
      center: center,
      radius: 1,
      colors: [glow, fade, ColorManager.libraryBase],
      stops: const [0, .42, .88],
      transform: EllipseTransform(center, rx, .58 * 1.4142),
    );
  }
}
