import 'package:flutter/material.dart';
import 'package:learnflex/core/design/blur_manager.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:media_kit/media_kit.dart';

import 'markers.dart';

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
      padding: const EdgeInsets.all(AppScale.s4),
      decoration: BoxDecoration(
        color: ColorManager.fill,
        borderRadius: BorderRadius.circular(AppRadii.pill),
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
                  minimumSize: const Size(0, AppScale.s36),
                  padding: const EdgeInsets.symmetric(horizontal: AppScale.s16),
                  shape: AppBorders.stadium,
                  backgroundColor: i == selected
                      ? ColorManager.accent
                      : ColorManager.transparent,
                  foregroundColor: i == selected
                      ? ColorManager.white
                      : ColorManager.muted,
                  textStyle: AppTextStyles.semiBold(size: AppFontSize.s14),
                ),
                child: Text(labels[i]),
              ),
            ),
        ],
      ),
    );
  }
}

const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

String _rate(double r) => '${r == r.roundToDouble() ? r.toInt() : r}×';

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
    required this.onTranslateLine,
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
  final VoidCallback onTranslateLine;
  final VoidCallback? onSpeech; // make subtitles from the audio
  final List<Marker> markers; // unknown words, at player time
  final bool pauseOnUnknown;
  final VoidCallback? onPauseOnUnknown;

  @override
  Widget build(BuildContext context) {
    final s = player.stream;
    final (a, b) = loop;
    final muted = AppTextStyles.readout(size: AppFontSize.s14);
    return GlassPanel(
      radius: AppRadii.control,
      padding: const EdgeInsets.fromLTRB(
        AppScale.s18,
        AppScale.s12,
        AppScale.s18,
        AppScale.s10,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StreamBuilder(
            stream: s.position,
            builder: (_, _) =>
                _Timeline(player: player, loop: loop, markers: markers),
          ),
          const SizedBox(height: AppScale.s2),
          Row(
            children: [
              StreamBuilder(
                stream: s.playing,
                builder: (_, _) {
                  final playing = player.state.playing;
                  return CtlButton(
                    label: playing ? context.l10n.pause : context.l10n.play,
                    onPressed: player.playOrPause,
                    child: Icon(
                      playing ? AppIcons.pause : AppIcons.play,
                      size: AppSize.controlIconLarge,
                    ),
                  );
                },
              ),
              CtlButton(
                label: context.l10n.replayLineKey,
                onPressed: onReplay,
                child: const Icon(
                  AppIcons.replay,
                  size: AppSize.controlIcon,
                ),
              ),
              CtlButton(
                label: context.l10n.replaySlowKey,
                onPressed: onReplaySlow,
                child: Text(
                  '.75×',
                  style: AppTextStyles.bold(size: AppFontSize.s13),
                ),
              ),
              CtlButton(
                label: context.l10n.translateLineKey,
                onPressed: onTranslateLine,
                child: const Icon(
                  AppIcons.translate,
                  size: AppSize.controlIconSmall,
                ),
              ),
              CtlButton(
                label: context.l10n.nextFrame,
                onPressed: onFrameStep,
                child: const Icon(
                  AppIcons.skipNext,
                  size: AppSize.controlIcon,
                ),
              ),
              CtlButton(
                label: a == null
                    ? context.l10n.loopStart
                    : b == null
                    ? context.l10n.loopEnd
                    : context.l10n.loopClear,
                onPressed: onAbLoop,
                background: a == null ? null : ColorManager.accent,
                child: Text(
                  b != null ? 'A-B' : (a != null ? 'A-' : 'A-B'),
                  style: AppTextStyles.bold(size: AppFontSize.s12),
                ),
              ),
              const SizedBox(width: AppScale.s6),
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
                  tooltip: context.l10n.speed,
                  initialValue: player.state.rate,
                  onSelected: player.setRate,
                  itemBuilder: (_) => [
                    for (final r in speeds)
                      PopupMenuItem(value: r, child: Text(_rate(r))),
                  ],
                  child: SizedBox(
                    height: AppSize.controlButton,
                    child: Center(
                      child: Text(
                        _rate(player.state.rate),
                        style: muted.copyWith(
                          fontWeight: FontWeightManager.semiBold,
                        ),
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
                    ? context.l10n.stopPausingOnUnknown
                    : context.l10n.pauseOnUnknown,
                onPressed: onPauseOnUnknown,
                background: pauseOnUnknown ? ColorManager.accent : null,
                child: const Icon(
                  AppIcons.frontHand,
                  size: AppScale.s19,
                ),
              ),
              CtlButton(
                label: blur
                    ? context.l10n.showSubtitles
                    : context.l10n.blurSubtitles,
                onPressed: onBlur,
                background: blur ? ColorManager.accent : null,
                child: Icon(
                  blur
                      ? AppIcons.visibilityOff
                      : AppIcons.visibility,
                  size: AppSize.controlIconSmall,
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
                label: fullscreen
                    ? context.l10n.exitFullscreen
                    : context.l10n.fullscreen,
                onPressed: onFullscreen,
                child: Icon(
                  fullscreen
                      ? AppIcons.fullscreenExit
                      : AppIcons.fullscreen,
                  size: AppSize.controlIcon,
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

  static String _label(AppLocalizations l10n, dynamic t) {
    final int? n = t.channelscount;
    final channels = switch (n) {
      null => null,
      1 => l10n.audioMono,
      2 => l10n.audioStereo,
      6 => '5.1',
      8 => '7.1',
      _ => l10n.channelsShort(n),
    };
    final parts = <String?>[t.language, t.title, t.codec, channels];
    final text = parts.whereType<String>().where((p) => p.isNotEmpty);
    return text.isEmpty ? l10n.trackLabel(t.id) : text.join(' · ');
  }

  static PopupMenuEntry<Object> _header(String text) => PopupMenuItem(
    enabled: false,
    height: AppScale.s32,
    child: Text(text, style: AppTextStyles.muted),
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
      items: _items(context, playing),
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
    label: context.l10n.audioSubtitles,
    onPressed: () => _open(context),
    child: const Icon(AppIcons.subtitles, size: AppSize.controlIconSmall),
  );

  List<PopupMenuEntry<Object>> _items(BuildContext context, String playing) {
    final audio = player.state.tracks.audio.where(_real);
    return [
      _header(context.l10n.audio),
      if (audio.isEmpty) _header(context.l10n.noAudioTracks),
      for (final t in audio)
        CheckedPopupMenuItem(
          value: t,
          checked: t.id == playing,
          child: Text(_label(context.l10n, t)),
        ),
      const PopupMenuDivider(),
      _header(context.l10n.subtitles),
      CheckedPopupMenuItem(
        value: 'off',
        checked: source == null,
        child: Text(context.l10n.off),
      ),
      for (final s in sources)
        CheckedPopupMenuItem(
          value: s,
          enabled: s['image'] != true,
          checked: sameSource(s, source),
          child: Text(
            s['image'] == true
                ? context.l10n.imageSubtitleTrack(_sourceLabel(s))
                : _sourceLabel(s),
          ),
        ),
      PopupMenuItem(value: 'file', child: Text(context.l10n.loadSubtitleFile)),
      PopupMenuItem(
        value: 'speech',
        enabled: onSpeech != null,
        child: Text(context.l10n.makeSubtitles),
      ),
      const PopupMenuDivider(),
      _header(context.l10n.secondLine),
      CheckedPopupMenuItem(
        value: ('native', null),
        checked: nativeSource == null,
        child: Text(context.l10n.off),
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
          label: volume == 0 ? context.l10n.unmute : context.l10n.mute,
          onPressed: () => player.setVolume(volume == 0 ? 100 : 0),
          child: Icon(
            volume == 0 ? AppIcons.volumeOff : AppIcons.volumeUp,
            size: AppSize.controlIconSmall,
          ),
        ),
        SizedBox(
          width: AppSize.sliderWidth,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: AppSize.sliderTrackHeight,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: AppSize.sliderThumbRadius,
              ),
              overlayShape: SliderComponentShape.noOverlay,
              activeTrackColor: ColorManager.text,
              inactiveTrackColor: ColorManager.track,
              thumbColor: ColorManager.white,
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
            for (final t in terms.take(8))
              Text(
                t.replaceAll('\n', ' '),
                style: AppTextStyles.sized(
                  AppFontSize.s14,
                  color: ColorManager.text,
                ),
              ),
            if (terms.length > 8)
              Text(
                context.l10n.moreTerms(terms.length - 8),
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

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    if (loopA != null && loopB != null) {
      canvas.drawRect(
        Rect.fromLTRB(size.width * loopA!, y - AppSize.loopBarHalfHeight, size.width * loopB!, y + AppSize.loopBarHalfHeight),
        Paint()..color = ColorManager.expression.withValues(alpha: .35),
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
      RRect.fromLTRBR(0, y - AppSize.railHalfHeight, x, y + AppSize.railHalfHeight, Radius.circular(AppRadii.track)),
      Paint()..color = ColorManager.progress,
    );
    for (final c in clusters) {
      _marker(canvas, Offset(c.x, y), c);
    }
    canvas.drawCircle(
      Offset(x, y),
      AppSize.knobGlowRadius,
      Paint()
        ..color = ColorManager.progress.withValues(alpha: .6)
        ..maskFilter = AppBlur.glow,
    );
    canvas.drawCircle(
      Offset(x, y),
      AppSize.knobRadius,
      Paint()..color = ColorManager.white,
    );
  }

  /// Words: a round dot. Expressions: a diamond in the expression colour. Several: a bigger
  /// shape with the count in it.
  static void _marker(Canvas canvas, Offset at, MarkerCluster c) {
    final n = c.markers.length;
    final paint = Paint()
      ..color = c.expression
          ? ColorManager.expression
          : ColorManager.accentSoft;
    final r = n == 1 ? AppScale.s3_5 : AppScale.s7;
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
        style: AppTextStyles.bold(
          size: AppFontSize.s8_5,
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
