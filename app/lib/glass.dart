import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:media_kit/media_kit.dart';

import 'markers.dart';

/// Frosted panel: blur behind, dark translucent fill, hairline border.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = AppRadii.panel,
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
          sigmaX: ColorManager.glassBlurSigma,
          sigmaY: ColorManager.glassBlurSigma,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ColorManager.glass,
            borderRadius: shape,
            border: Border.all(color: ColorManager.glassBorder),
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
                      ? ColorManager.accent
                      : Colors.transparent,
                  foregroundColor: i == selected ? Colors.white : ColorManager.muted,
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
        foregroundColor: ColorManager.text,
        backgroundColor: background,
        hoverColor: Colors.white.withValues(alpha: .12),
      ),
      icon: child,
    );
  }
}

const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

String _rate(double r) => '${r == r.roundToDouble() ? r.toInt() : r}×';

String clock(Duration d) {
  final s = d.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  return s >= 3600
      ? '${s ~/ 3600}:${two(s ~/ 60 % 60)}:${two(s % 60)}'
      : '${two(s ~/ 60)}:${two(s % 60)}';
}

/// Floating control bar: timeline on top, transport and toggles below.
/// Reads playback state straight from [player]; loop and fullscreen live in the screen.
class ControlBar extends StatelessWidget {
  const ControlBar({
    super.key,
    required this.player,
    required this.loop,
    required this.fullscreen,
    required this.onAbLoop,
    required this.onFrameStep,
    required this.onFullscreen,
    required this.sources,
    required this.source,
    required this.onSource,
    required this.onLoadFile,
    required this.nativeSource,
    required this.onNative,
    required this.blur,
    required this.onBlur,
    required this.onReplay,
    required this.onReplaySlow,
    this.onSpeech,
    this.markers = const [],
    this.pauseOnUnknown = false,
    this.onPauseOnUnknown,
  });

  final Player player;
  final (Duration?, Duration?) loop;
  final bool fullscreen;
  final VoidCallback onAbLoop;
  final VoidCallback onFrameStep;
  final VoidCallback onFullscreen;
  final List<SubSource> sources;
  final SubSource? source;
  final ValueChanged<SubSource?> onSource;
  final VoidCallback onLoadFile;
  final SubSource? nativeSource;
  final ValueChanged<SubSource?> onNative;
  final bool blur;
  final VoidCallback onBlur;
  final VoidCallback onReplay;
  final VoidCallback onReplaySlow;
  final VoidCallback? onSpeech; // make subtitles from the audio
  final List<Marker> markers; // unknown words, at player time
  final bool pauseOnUnknown;
  final VoidCallback? onPauseOnUnknown;

  @override
  Widget build(BuildContext context) {
    final s = player.stream;
    final (a, b) = loop;
    const muted = TextStyle(
      fontSize: 14,
      color: ColorManager.muted,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    return GlassPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StreamBuilder(
            stream: s.position,
            builder: (_, _) =>
                _Timeline(player: player, loop: loop, markers: markers),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              StreamBuilder(
                stream: s.playing,
                builder: (_, _) {
                  final playing = player.state.playing;
                  return CtlButton(
                    label: playing ? 'Pause' : 'Play',
                    onPressed: player.playOrPause,
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 26,
                    ),
                  );
                },
              ),
              CtlButton(
                label: 'Replay line (R)',
                onPressed: onReplay,
                child: const Icon(Icons.replay_rounded, size: 22),
              ),
              CtlButton(
                label: 'Replay line at 0.75× (S)',
                onPressed: onReplaySlow,
                child: const Text(
                  '.75×',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              CtlButton(
                label: 'Next frame',
                onPressed: onFrameStep,
                child: const Icon(Icons.skip_next_rounded, size: 22),
              ),
              CtlButton(
                label: a == null
                    ? 'Set loop start'
                    : b == null
                    ? 'Set loop end'
                    : 'Clear loop',
                onPressed: onAbLoop,
                background: a == null ? null : ColorManager.accent,
                child: Text(
                  b != null ? 'A-B' : (a != null ? 'A-' : 'A-B'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              StreamBuilder(
                stream: s.position,
                builder: (_, _) => Text(
                  '${clock(player.state.position)} / ${clock(player.state.duration)}',
                  style: muted,
                ),
              ),
              const Spacer(),
              StreamBuilder(
                stream: s.rate,
                builder: (_, _) => PopupMenuButton<double>(
                  tooltip: 'Speed',
                  initialValue: player.state.rate,
                  onSelected: player.setRate,
                  itemBuilder: (_) => [
                    for (final r in speeds)
                      PopupMenuItem(value: r, child: Text(_rate(r))),
                  ],
                  child: SizedBox(
                    height: 44,
                    child: Center(
                      child: Text(
                        _rate(player.state.rate),
                        style: muted.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ),
              StreamBuilder(
                stream: s.volume,
                builder: (_, _) => _Volume(player: player),
              ),
              CtlButton(
                label: pauseOnUnknown
                    ? 'Stop pausing on unknown words'
                    : 'Pause on unknown words',
                onPressed: onPauseOnUnknown,
                background: pauseOnUnknown ? ColorManager.accent : null,
                child: const Icon(Icons.front_hand_outlined, size: 19),
              ),
              CtlButton(
                label: blur ? 'Show subtitles (B)' : 'Blur subtitles (B)',
                onPressed: onBlur,
                background: blur ? ColorManager.accent : null,
                child: Icon(
                  blur
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                ),
              ),
              _TracksMenu(
                player: player,
                sources: sources,
                source: source,
                onSource: onSource,
                onLoadFile: onLoadFile,
                onSpeech: onSpeech,
                nativeSource: nativeSource,
                onNative: onNative,
              ),
              CtlButton(
                label: fullscreen ? 'Exit fullscreen' : 'Fullscreen',
                onPressed: onFullscreen,
                child: Icon(
                  fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  size: 22,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A subtitle source from the sidecar: {kind, locator, lang, codec, title, image}.
typedef SubSource = Map<String, dynamic>;

bool sameSource(SubSource? a, SubSource? b) =>
    a?['kind'] == b?['kind'] && a?['locator'] == b?['locator'];

/// Audio tracks (switched in mpv) and subtitle sources (found by the sidecar, drawn
/// by the app's own overlay) in one menu.
class _TracksMenu extends StatelessWidget {
  const _TracksMenu({
    required this.player,
    required this.sources,
    required this.source,
    required this.onSource,
    required this.onLoadFile,
    required this.onSpeech,
    required this.nativeSource,
    required this.onNative,
  });

  final Player player;
  final List<SubSource> sources;
  final SubSource? source;
  final ValueChanged<SubSource?> onSource;
  final VoidCallback onLoadFile;
  final VoidCallback? onSpeech;
  final SubSource? nativeSource;
  final ValueChanged<SubSource?> onNative;

  static String _sourceLabel(SubSource s) => [
    s['lang'],
    s['title'],
    s['codec'],
  ].whereType<String>().where((p) => p.isNotEmpty).join(' · ');

  // mpv lists 'auto' and 'no' as tracks too.
  static bool _real(dynamic t) => t.id != 'auto' && t.id != 'no';

  static String _label(dynamic t) {
    final int? n = t.channelscount;
    final channels = switch (n) {
      null => null,
      1 => 'mono',
      2 => 'stereo',
      6 => '5.1',
      8 => '7.1',
      _ => '$n ch',
    };
    final parts = <String?>[t.language, t.title, t.codec, channels];
    final text = parts.whereType<String>().where((p) => p.isNotEmpty);
    return text.isEmpty ? 'Track ${t.id}' : text.join(' · ');
  }

  static PopupMenuEntry<Object> _header(String text) => PopupMenuItem(
    enabled: false,
    height: 32,
    child: Text(text, style: const TextStyle(color: ColorManager.muted)),
  );

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
      Offset.zero & overlay.size,
    );
    // media_kit reports 'auto' until a track is set by hand; mpv's `aid` is the real one.
    final playing = await (player.platform as NativePlayer).getProperty('aid');
    if (!context.mounted) return;
    final picked = await showMenu<Object>(
      context: context,
      position: position,
      items: _items(playing),
    );
    switch (picked) {
      case AudioTrack t:
        player.setAudioTrack(t);
      case 'off':
        onSource(null);
      case ('native', final SubSource? s):
        onNative(s);
      case 'file':
        onLoadFile();
      case 'speech':
        onSpeech?.call();
      case SubSource s:
        onSource(s);
    }
  }

  @override
  Widget build(BuildContext context) => CtlButton(
    label: 'Audio and subtitles',
    onPressed: () => _open(context),
    child: const Icon(Icons.subtitles_outlined, size: 20),
  );

  List<PopupMenuEntry<Object>> _items(String playing) {
    final audio = player.state.tracks.audio.where(_real);
    return [
      _header('Audio'),
      if (audio.isEmpty) _header('No audio tracks'),
      for (final t in audio)
        CheckedPopupMenuItem(
          value: t,
          checked: t.id == playing,
          child: Text(_label(t)),
        ),
      const PopupMenuDivider(),
      _header('Subtitles'),
      CheckedPopupMenuItem(
        value: 'off',
        checked: source == null,
        child: const Text('Off'),
      ),
      for (final s in sources)
        CheckedPopupMenuItem(
          value: s,
          enabled: s['image'] != true,
          checked: sameSource(s, source),
          child: Text(
            s['image'] == true
                ? '${_sourceLabel(s)} · image-based, can\'t be read'
                : _sourceLabel(s),
          ),
        ),
      const PopupMenuItem(value: 'file', child: Text('Load subtitle file…')),
      PopupMenuItem(
        value: 'speech',
        enabled: onSpeech != null,
        child: const Text('Make subtitles from the audio'),
      ),
      const PopupMenuDivider(),
      _header('Second line (L)'),
      CheckedPopupMenuItem(
        value: ('native', null),
        checked: nativeSource == null,
        child: const Text('Off'),
      ),
      for (final s in sources.where((s) => s['image'] != true))
        CheckedPopupMenuItem(
          value: ('native', s),
          checked: sameSource(s, nativeSource),
          child: Text(_sourceLabel(s)),
        ),
    ];
  }
}

/// Mute button plus a short slider. media_kit volume runs 0–100.
class _Volume extends StatelessWidget {
  const _Volume({required this.player});

  final Player player;

  @override
  Widget build(BuildContext context) {
    final volume = player.state.volume;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CtlButton(
          label: volume == 0 ? 'Unmute' : 'Mute',
          onPressed: () => player.setVolume(volume == 0 ? 100 : 0),
          child: Icon(
            volume == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            size: 20,
          ),
        ),
        SizedBox(
          width: 80,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: SliderComponentShape.noOverlay,
              activeTrackColor: ColorManager.text,
              inactiveTrackColor: Colors.white.withValues(alpha: .16),
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: volume.clamp(0, 100),
              max: 100,
              onChanged: player.setVolume,
            ),
          ),
        ),
      ],
    );
  }
}

/// Seek bar: tap to jump, drag to scrub (seeks on release). Unknown-word markers sit on the
/// track; hovering one lists its words, clicking it seeks to 2 s before its line.
class _Timeline extends StatefulWidget {
  const _Timeline({
    required this.player,
    required this.loop,
    required this.markers,
  });

  final Player player;
  final (Duration?, Duration?) loop;
  final List<Marker> markers;

  @override
  State<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<_Timeline> {
  double? drag;
  MarkerCluster? hovered;
  double width = 0;
  final link = LayerLink();
  final portal = OverlayPortalController();

  static MarkerCluster? _near(List<MarkerCluster> clusters, double x) {
    MarkerCluster? best;
    for (final c in clusters) {
      final d = (c.x - x).abs();
      if (d <= 6 && (best == null || d < (best.x - x).abs())) best = c;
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
    final state = widget.player.state;
    final total = state.duration.inMilliseconds;
    double? at(Duration? d) => d == null || total == 0
        ? null
        : (d.inMilliseconds / total).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, c) {
        width = c.maxWidth;
        final clusters = clusterMarkers(
          widget.markers,
          state.duration,
          c.maxWidth,
        );
        double frac(Offset p) => (p.dx / c.maxWidth).clamp(0.0, 1.0);
        void seek(double f) => widget.player.seek(state.duration * f);
        void tap(Offset p) {
          final hit = _near(clusters, p.dx);
          if (hit == null) return seek(frac(p));
          final to = hit.first - const Duration(seconds: 2);
          widget.player.seek(to.isNegative ? Duration.zero : to);
        }

        return OverlayPortal(
          controller: portal,
          overlayChildBuilder: (_) {
            // Centred over the marker, but kept inside the bar near either end.
            final x = hovered?.x ?? 0;
            final (anchor, dx) = x < 130
                ? (Alignment.bottomLeft, x - 12)
                : x > width - 130
                ? (Alignment.bottomRight, x + 12)
                : (Alignment.bottomCenter, x);
            return Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: link,
                targetAnchor: Alignment.topLeft,
                followerAnchor: anchor,
                offset: Offset(dx, -10),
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
                  height: 18,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _TimelinePainter(
                      drag ?? at(state.position) ?? 0,
                      at(widget.loop.$1),
                      at(widget.loop.$2),
                      clusters,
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

  @override
  Widget build(BuildContext context) {
    final c = cluster;
    if (c == null) return const SizedBox.shrink();
    final terms = c.terms;
    return IgnorePointer(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xF016181F),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ColorManager.glassBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final t in terms.take(8))
              Text(
                t.replaceAll('\n', ' '),
                style: const TextStyle(fontSize: 14, color: ColorManager.text),
              ),
            if (terms.length > 8)
              Text(
                '+${terms.length - 8} more',
                style: const TextStyle(fontSize: 12, color: ColorManager.muted),
              ),
            Text(
              clock(c.first),
              style: const TextStyle(fontSize: 12, color: ColorManager.muted),
            ),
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

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    if (loopA != null && loopB != null) {
      canvas.drawRect(
        Rect.fromLTRB(size.width * loopA!, y - 4, size.width * loopB!, y + 4),
        Paint()..color = ColorManager.expression.withValues(alpha: .35),
      );
    }
    for (final f in [loopA, loopB]) {
      if (f != null) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(size.width * f, y),
            width: 2,
            height: 14,
          ),
          Paint()..color = ColorManager.expression,
        );
      }
    }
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
      Paint()..color = ColorManager.progress,
    );
    for (final c in clusters) {
      _marker(canvas, Offset(c.x, y), c);
    }
    canvas.drawCircle(
      Offset(x, y),
      9,
      Paint()
        ..color = ColorManager.progress.withValues(alpha: .6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(Offset(x, y), 7, Paint()..color = Colors.white);
  }

  /// Words: a round dot. Expressions: a diamond in the expression colour. Several: a bigger
  /// shape with the count in it.
  static void _marker(Canvas canvas, Offset at, MarkerCluster c) {
    final n = c.markers.length;
    final paint = Paint()
      ..color = c.expression ? ColorManager.expression : ColorManager.accentSoft;
    final r = n == 1 ? 3.5 : 7.0;
    if (c.expression) {
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - r - 1)
          ..lineTo(at.dx + r + 1, at.dy)
          ..lineTo(at.dx, at.dy + r + 1)
          ..lineTo(at.dx - r - 1, at.dy)
          ..close(),
        paint,
      );
    } else {
      canvas.drawCircle(at, r, paint);
    }
    if (n == 1) return;
    final label = TextPainter(
      text: TextSpan(
        text: n > 99 ? '99+' : '$n',
        style: const TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w700,
          color: ColorManager.bg,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, at - Offset(label.width / 2, label.height / 2));
  }

  // Clusters are rebuilt with every position tick anyway.
  @override
  bool shouldRepaint(_TimelinePainter old) => true;
}
