import 'package:flutter/material.dart';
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
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/marker.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/domain/usecases/replay_line.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

import 'timeline.dart';
import 'tracks_menu.dart';
import 'volume_bar.dart';

/// The speeds the menu offers (SPEC › Video playback): half speed to double, by
/// quarters. It sits with the control bar because the bar is the only thing that
/// draws it.
const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

String _rate(double r) => '${r == r.roundToDouble() ? r.toInt() : r}×';

/// Floating control bar: timeline on top, transport and toggles below.
///
/// What the engine is doing is read from [player]; the loop and fullscreen come
/// from the caller's controls cubit, and everything that needs the open file or
/// the deck — the sources, the blur, the replay — is a callback.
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

  final VideoPlayerRepository player;
  final LoopRange loop;
  final bool fullscreen;
  final VoidCallback onAbLoop;
  final VoidCallback onFrameStep;
  final VoidCallback onFullscreen;
  final List<SubtitleSource> sources;
  final SubtitleSource? source;
  final ValueChanged<SubtitleSource?> onSource;
  final VoidCallback onLoadFile;
  final SubtitleSource? nativeSource;
  final ValueChanged<SubtitleSource?> onNative;
  final bool blur;
  final VoidCallback onBlur;
  final VoidCallback onReplay;
  final VoidCallback onReplaySlow;
  final VoidCallback onTranslateLine;
  final VoidCallback? onSpeech; // make subtitles from the audio
  final List<Marker> markers; // unknown and saved words, at player time
  final bool pauseOnUnknown;
  final VoidCallback? onPauseOnUnknown;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.readout(size: AppFontSize.s14);
    final a = loop.a;
    final b = loop.b;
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
          StreamBuilder<Duration>(
            stream: player.position,
            builder: (_, _) =>
                Timeline(player: player, loop: loop, markers: markers),
          ),
          const SizedBox(height: AppScale.s2),
          Row(
            children: [
              StreamBuilder<PlaybackSnapshot>(
                stream: player.state,
                initialData: player.now,
                builder: (_, snapshot) {
                  final playing = snapshot.data!.playing;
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
                child: const Icon(AppIcons.replay, size: AppSize.controlIcon),
              ),
              CtlButton(
                label: context.l10n.replaySlowKey,
                onPressed: onReplaySlow,
                child: Text(
                  _rate(ReplayLine.slowRate),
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
                child: const Icon(AppIcons.skipNext, size: AppSize.controlIcon),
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
              StreamBuilder<Duration>(
                stream: player.position,
                builder: (_, _) => Text(
                  '${clock(player.positionNow)} / ${clock(player.now.duration)}',
                  style: muted,
                ),
              ),
              const Spacer(),
              StreamBuilder<PlaybackSnapshot>(
                stream: player.state,
                initialData: player.now,
                builder: (_, snapshot) => PopupMenuButton<double>(
                  tooltip: context.l10n.speed,
                  initialValue: snapshot.data!.rate,
                  onSelected: player.setRate,
                  itemBuilder: (_) => [
                    for (final r in speeds)
                      PopupMenuItem(value: r, child: Text(_rate(r))),
                  ],
                  child: SizedBox(
                    height: AppSize.controlButton,
                    child: Center(
                      child: Text(
                        _rate(snapshot.data!.rate),
                        style: muted.copyWith(
                          fontWeight: FontWeightManager.semiBold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              StreamBuilder<PlaybackSnapshot>(
                stream: player.state,
                initialData: player.now,
                builder: (_, _) => VolumeBar(player: player),
              ),
              CtlButton(
                label: pauseOnUnknown
                    ? context.l10n.stopPausingOnUnknown
                    : context.l10n.pauseOnUnknown,
                onPressed: onPauseOnUnknown,
                background: pauseOnUnknown ? ColorManager.accent : null,
                child: const Icon(AppIcons.frontHand, size: AppScale.s19),
              ),
              CtlButton(
                label: blur
                    ? context.l10n.showSubtitles
                    : context.l10n.blurSubtitles,
                onPressed: onBlur,
                background: blur ? ColorManager.accent : null,
                child: Icon(
                  blur ? AppIcons.visibilityOff : AppIcons.visibility,
                  size: AppSize.controlIconSmall,
                ),
              ),
              TracksMenu(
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
                  fullscreen ? AppIcons.fullscreenExit : AppIcons.fullscreen,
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
