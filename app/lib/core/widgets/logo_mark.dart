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

  final double markSize;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      LogoMark(size: markSize),
      SizedBox(width: markSize * .3),
      Text('Learnflex', style: style),
    ],
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  static const _stem = ColorManager.white;
  // The light indigo, for dark grounds, rather than the accent the buttons use.
  static const _bar = ColorManager.accentSoft;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120); // drawn on the logo's 120×120 grid
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final stroke = Path()
      ..moveTo(32, 20)
      ..lineTo(32, 84)
      ..arcToPoint(const Offset(64, 84), radius: const Radius.circular(16), clockwise: false)
      ..lineTo(64, 40)
      ..arcToPoint(const Offset(80, 24), radius: const Radius.circular(16))
      ..lineTo(88, 24);
    canvas.drawPath(stroke, pen..color = _stem);
    canvas.drawLine(const Offset(50, 56), const Offset(78, 56), pen..color = _bar);
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}
