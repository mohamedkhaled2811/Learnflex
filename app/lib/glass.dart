import 'dart:ui';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Frosted panel: blur behind, dark translucent fill, hairline border.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = Tokens.panelRadius,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: Tokens.glassBlur,
          sigmaY: Tokens.glassBlur,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Tokens.glass,
            borderRadius: shape,
            border: Border.all(color: Tokens.glassBorder),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Segmented pill switch (Feed / Cards / Chat).
class PillTabs extends StatelessWidget {
  const PillTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
              selected: i == selected,
              child: TextButton(
                onPressed: () => onChanged(i),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: const StadiumBorder(),
                  backgroundColor: i == selected
                      ? Tokens.accent
                      : Colors.transparent,
                  foregroundColor: i == selected ? Colors.white : Tokens.muted,
                  textStyle: const TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(labels[i]),
              ),
            ),
        ],
      ),
    );
  }
}

/// Round 44 px control button. Keeps full color when it has no handler yet.
class CtlButton extends StatelessWidget {
  const CtlButton({
    super.key,
    required this.label,
    required this.child,
    this.onPressed,
    this.background,
  });

  final String label;
  final Widget child;
  final VoidCallback? onPressed;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      onPressed: onPressed ?? () {},
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        foregroundColor: Tokens.text,
        backgroundColor: background,
        hoverColor: Colors.white.withValues(alpha: .12),
      ),
      icon: child,
    );
  }
}

/// Floating control bar: timeline on top, transport and toggles below.
class ControlBar extends StatelessWidget {
  const ControlBar({super.key, required this.progress, required this.time});

  final double progress;
  final String time;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 18,
            child: CustomPaint(
              painter: _TimelinePainter(progress),
              size: Size.infinite,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const CtlButton(
                label: 'Play',
                child: Icon(Icons.play_arrow_rounded, size: 26),
              ),
              const CtlButton(
                label: 'Replay line',
                child: Icon(Icons.replay_rounded, size: 22),
              ),
              const CtlButton(
                label: 'Replay line at 0.75×',
                child: Text(
                  '.75×',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                time,
                style: const TextStyle(
                  fontSize: 14,
                  color: Tokens.muted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              const CtlButton(
                label: 'Blur subtitles',
                child: Icon(Icons.visibility_outlined, size: 20),
              ),
              const CtlButton(
                label: 'Subtitles',
                child: Icon(Icons.subtitles_outlined, size: 20),
              ),
              const CtlButton(
                label: 'Fullscreen',
                child: Icon(Icons.fullscreen_rounded, size: 22),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final track = RRect.fromLTRBR(
      0,
      y - 2,
      size.width,
      y + 2,
      const Radius.circular(2),
    );
    canvas.drawRRect(
      track,
      Paint()..color = Colors.white.withValues(alpha: .16),
    );
    final x = size.width * progress.clamp(0, 1);
    canvas.drawRRect(
      RRect.fromLTRBR(0, y - 2, x, y + 2, const Radius.circular(2)),
      Paint()..color = Tokens.progress,
    );
    canvas.drawCircle(
      Offset(x, y),
      9,
      Paint()
        ..color = Tokens.progress.withValues(alpha: .6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(Offset(x, y), 7, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_TimelinePainter old) => old.progress != progress;
}
