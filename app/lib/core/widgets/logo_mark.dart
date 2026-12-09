import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';

/// The Learnflex mark: a lowercase l that bends into an f in one line, with an
/// indigo crossbar. The app icon (assets/logo/app_icon.svg) draws the same paths.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = AppSize.logoMark});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _LogoPainter());
}

/// The mark and the "Learnflex" name beside it, as the title bar and the screens show it.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, required this.markSize, this.style});

  /// The gap before the name, as a fraction of the mark's size.
  static const _markGap = .3;

  final double markSize;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      LogoMark(size: markSize),
      SizedBox(width: markSize * _markGap),
      Text('Learnflex', style: style),
    ],
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  /// The mark is drawn on this square grid, then scaled to the size it is asked
  /// for.
  static const _grid = 120.0;
  static const _strokeWidth = 14.0;

  /// The radius the two bends of the stroke turn on.
  static const _bendRadius = 16.0;

  static const _stem = ColorManager.white;
  // The light indigo, for dark grounds, rather than the accent the buttons use.
  static Color get _bar => ColorManager.accentSoft;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _grid);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final stroke = Path()
      ..moveTo(32, 20)
      ..lineTo(32, 84)
      ..arcToPoint(
        const Offset(64, 84),
        radius: const Radius.circular(_bendRadius),
        clockwise: false,
      )
      ..lineTo(64, 40)
      ..arcToPoint(
        const Offset(80, 24),
        radius: const Radius.circular(_bendRadius),
      )
      ..lineTo(88, 24);
    canvas.drawPath(stroke, pen..color = _stem);
    canvas.drawLine(
      const Offset(50, 56),
      const Offset(78, 56),
      pen..color = _bar,
    );
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}
