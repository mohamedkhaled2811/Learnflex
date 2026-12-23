import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/blur_manager.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/marker.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';

/// Seek bar: tap to jump, drag to scrub (seeks on release). Unknown- and saved-word markers sit on the
/// track; hovering one lists its words, clicking it seeks to 2 s before its line.
class Timeline extends StatefulWidget {
  const Timeline({
    super.key,
    required this.player,
    required this.loop,
    required this.markers,
    required this.onSeek,
  });

  final VideoPlayerRepository player;
  final LoopRange loop;
  final List<Marker> markers;

  /// Seeks to a spot and saves it as where the learner now is.
  final Future<void> Function(Duration) onSeek;

  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline> {
  double? drag;
  MarkerCluster? hovered;
  double width = 0;
  final link = LayerLink();
  final portal = OverlayPortalController();

  /// How close the pointer has to be to a marker to be taken as hovering it.
  static const _reach = 6.0;

  /// Clicking a marker seeks this far before its line, so the learner hears the
  /// words leading into it.
  static const _runUp = Duration(seconds: 2);

  /// How far the seek bar's increase and decrease move playback.
  static const _seekStep = Duration(seconds: 5);

  /// How near either end of the bar a marker list turns inward rather than
  /// centring over it.
  static const _edge = 130.0;

  static MarkerCluster? _near(List<MarkerCluster> clusters, double x) {
    MarkerCluster? best;
    for (final c in clusters) {
      final d = (c.x - x).abs();
      if (d <= _reach && (best == null || d < (best.x - x).abs())) best = c;
    }
    return best;
  }

  void _hover(MarkerCluster? c) {
    if (c?.x == hovered?.x) return;
    setState(() => hovered = c);
    c == null ? portal.hide() : portal.show();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.player.now.duration.inMilliseconds;
    double? at(Duration? d) => d == null || total == 0
        ? null
        : (d.inMilliseconds / total).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, c) {
        width = c.maxWidth;
        final clusters = clusterMarkers(
          widget.markers,
          widget.player.now.duration,
          c.maxWidth,
        );
        double frac(Offset p) => (p.dx / c.maxWidth).clamp(0.0, 1.0);
        void seek(double f) =>
            unawaited(widget.onSeek(widget.player.now.duration * f));
        void seekTo(Duration to) => unawaited(widget.onSeek(to));
        final duration = widget.player.now.duration;
        final position = drag == null
            ? widget.player.positionNow
            : duration * drag!;
        Duration stepped(Duration by) {
          final to = position + by;
          if (to.isNegative) return Duration.zero;
          return duration > Duration.zero && to > duration ? duration : to;
        }

        String positionLabel(Duration d) =>
            context.l10n.positionOf(clock(d), clock(duration));
        void tap(Offset p) {
          final hit = _near(clusters, p.dx);
          if (hit == null) return seek(frac(p));
          final to = hit.first - _runUp;
          seekTo(to.isNegative ? Duration.zero : to);
        }

        return OverlayPortal(
          controller: portal,
          overlayChildBuilder: (_) {
            // Centred over the marker, but kept inside the bar near either end.
            final x = hovered?.x ?? 0;
            final (anchor, dx) = x < _edge
                ? (Alignment.bottomLeft, x - AppScale.s12)
                : x > width - _edge
                ? (Alignment.bottomRight, x + AppScale.s12)
                : (Alignment.bottomCenter, x);
            return Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: link,
                targetAnchor: Alignment.topLeft,
                followerAnchor: anchor,
                offset: Offset(dx, -AppScale.s10),
                child: _MarkerList(hovered),
              ),
            );
          },
          child: CompositedTransformTarget(
            link: link,
            child: MouseRegion(
              cursor: hovered == null
                  ? MouseCursor.defer
                  : SystemMouseCursors.click,
              onHover: (e) => _hover(_near(clusters, e.localPosition.dx)),
              onExit: (_) => _hover(null),
              child: Semantics(
                slider: true,
                label: context.l10n.seek,
                value: positionLabel(position),
                increasedValue: positionLabel(stepped(_seekStep)),
                decreasedValue: positionLabel(stepped(-_seekStep)),
                onIncrease: () => seekTo(stepped(_seekStep)),
                onDecrease: () => seekTo(stepped(-_seekStep)),
                child: ExcludeSemantics(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => tap(d.localPosition),
                    onHorizontalDragStart: (d) =>
                        setState(() => drag = frac(d.localPosition)),
                    onHorizontalDragUpdate: (d) =>
                        setState(() => drag = frac(d.localPosition)),
                    onHorizontalDragEnd: (_) {
                      if (drag != null) seek(drag!);
                      setState(() => drag = null);
                    },
                    child: SizedBox(
                      height: AppSize.timelineHeight,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _TimelinePainter(
                          drag ?? at(widget.player.positionNow) ?? 0,
                          at(widget.loop.a),
                          at(widget.loop.b),
                          clusters,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The words under the hovered marker, above the timeline.
class _MarkerList extends StatelessWidget {
  const _MarkerList(this.cluster);

  final MarkerCluster? cluster;

  /// How many of a cluster's words are listed before the rest are counted.
  static const _listed = 8;

  @override
  Widget build(BuildContext context) {
    final c = cluster;
    if (c == null) return const SizedBox.shrink();
    final terms = c.terms;
    return IgnorePointer(
      child: Container(
        constraints: const BoxConstraints(maxWidth: AppScale.s260),
        padding: const EdgeInsets.symmetric(
          horizontal: AppScale.s12,
          vertical: AppScale.s8,
        ),
        decoration: BoxDecoration(
          color: ColorManager.popupSurface,
          borderRadius: BorderRadius.circular(AppRadii.notice),
          border: AppBorders.glass,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final t in terms.take(_listed))
              Text(
                t.replaceAll('\n', ' '),
                style: AppTextStyles.sized(
                  AppFontSize.s14,
                  color: ColorManager.text,
                ),
              ),
            if (terms.length > _listed)
              Text(
                context.l10n.moreTerms(terms.length - _listed),
                style: AppTextStyles.mutedAt(AppFontSize.s12),
              ),
            Text(clock(c.first), style: AppTextStyles.mutedAt(AppFontSize.s12)),
          ],
        ),
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter(this.progress, this.loopA, this.loopB, this.clusters);

  final double progress;
  final double? loopA;
  final double? loopB;
  final List<MarkerCluster> clusters;

  /// The loop's own tint over the stretch it covers.
  static const _loopFill = .35;

  /// The halo painted behind the knob.
  static const _knobGlow = .6;

  /// The widest count a marker can carry before it is written as "99+".
  static const _mostMarkers = 99;

  /// The diamond drawn for an expression is this much wider than a word's dot.
  static const _diamondWing = 1.0;

  /// How far a saved word's star reaches, as a share of a word dot's radius.
  static const _starReach = 1.1;

  /// How far in a star's inner corners sit, as a share of its points' reach.
  static const _starWaist = .5;

  /// The points of a saved word's star.
  static const _starPoints = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.center(Offset.zero).dy;
    if (loopA != null && loopB != null) {
      canvas.drawRect(
        Rect.fromLTRB(
          size.width * loopA!,
          y - AppSize.loopBarHalfHeight,
          size.width * loopB!,
          y + AppSize.loopBarHalfHeight,
        ),
        Paint()..color = ColorManager.expression.withValues(alpha: _loopFill),
      );
    }
    for (final f in [loopA, loopB]) {
      if (f != null) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(size.width * f, y),
            width: AppScale.s2,
            height: AppSize.markerHeight,
          ),
          Paint()..color = ColorManager.expression,
        );
      }
    }
    final track = RRect.fromLTRBR(
      0,
      y - AppSize.railHalfHeight,
      size.width,
      y + AppSize.railHalfHeight,
      Radius.circular(AppRadii.track),
    );
    canvas.drawRRect(track, Paint()..color = ColorManager.track);
    final x = size.width * progress.clamp(0, 1);
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        y - AppSize.railHalfHeight,
        x,
        y + AppSize.railHalfHeight,
        Radius.circular(AppRadii.track),
      ),
      Paint()..color = ColorManager.progress,
    );
    for (final c in clusters) {
      _marker(canvas, Offset(c.x, y), c);
    }
    canvas.drawCircle(
      Offset(x, y),
      AppSize.knobGlowRadius,
      Paint()
        ..color = ColorManager.progress.withValues(alpha: _knobGlow)
        ..maskFilter = AppBlur.glow,
    );
    canvas.drawCircle(
      Offset(x, y),
      AppSize.knobRadius,
      Paint()..color = ColorManager.white,
    );
  }

  /// Words: a round dot. Expressions: a diamond in the expression colour. Saved words: a
  /// star in the saved colour. Several: a bigger shape with the count in it.
  static void _marker(Canvas canvas, Offset at, MarkerCluster c) {
    final n = c.markers.length;
    final paint = Paint()
      ..color = c.saved
          ? ColorManager.saved
          : c.expression
          ? ColorManager.expression
          : ColorManager.accentSoft;
    final r = n == 1 ? AppScale.s3_5 : AppScale.s7;
    if (c.saved) {
      canvas.drawPath(_star(at, r * _starReach), paint);
    } else if (c.expression) {
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - r - _diamondWing)
          ..lineTo(at.dx + r + _diamondWing, at.dy)
          ..lineTo(at.dx, at.dy + r + _diamondWing)
          ..lineTo(at.dx - r - _diamondWing, at.dy)
          ..close(),
        paint,
      );
    } else {
      canvas.drawCircle(at, r, paint);
    }
    if (n == 1) return;
    final label = TextPainter(
      text: TextSpan(
        text: n > _mostMarkers ? '99+' : '$n',
        style: AppTextStyles.bold(
          size: AppFontSize.s8_5,
          color: ColorManager.bg,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, at - label.size.center(Offset.zero));
  }

  /// A star of [_starPoints] points around [at], one pointing up, reaching [reach].
  static Path _star(Offset at, double reach) {
    final path = Path();
    const corners = _starPoints * 2;
    for (var i = 0; i < corners; i++) {
      final d = i.isEven ? reach : reach * _starWaist;
      final a = -math.pi / 2 + i * math.pi / _starPoints;
      final p = at + Offset(math.cos(a), math.sin(a)) * d;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  // Clusters are rebuilt with every position tick anyway.
  @override
  bool shouldRepaint(_TimelinePainter old) => true;
}
