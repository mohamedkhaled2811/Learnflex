import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';

/// Mute button plus a short volume bar. The engine's volume runs 0–100.
///
/// A bar rather than a Material [Slider]: the Slider keeps its value indicator in an
/// [OverlayPortal], and in the pushed player route that portal serializes a semantics node that no
/// node claims as a child. The accessibility bridge rejects such an update and then stops updating
/// for the rest of the session, so the control that sets the volume is the last thing a screen
/// reader would hear about (flutter/flutter#190357). The node here is ours, and one node it is.
class VolumeBar extends StatelessWidget {
  const VolumeBar({super.key, required this.player});

  final VideoPlayerRepository player;

  static const _step = 10.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final volume = player.now.volume
        .clamp(0.0, PlaybackSnapshot.fullVolume)
        .toDouble();
    double stepped(double by) =>
        (volume + by).clamp(0.0, PlaybackSnapshot.fullVolume).toDouble();
    String percent(double v) => l10n.volumePercent(v.round());
    void to(Offset p) => player.setVolume(
      (p.dx / AppSize.sliderWidth).clamp(0.0, 1.0) *
          PlaybackSnapshot.fullVolume,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CtlButton(
          label: volume == 0 ? l10n.unmute : l10n.mute,
          onPressed: () =>
              player.setVolume(volume == 0 ? PlaybackSnapshot.fullVolume : 0),
          child: Icon(
            volume == 0 ? AppIcons.volumeOff : AppIcons.volumeUp,
            size: AppSize.controlIconSmall,
          ),
        ),
        Semantics(
          slider: true,
          label: l10n.volume,
          value: percent(volume),
          increasedValue: percent(stepped(_step)),
          decreasedValue: percent(stepped(-_step)),
          onIncrease: () => player.setVolume(stepped(_step)),
          onDecrease: () => player.setVolume(stepped(-_step)),
          // The bar speaks for itself through the node above; its own progress node is a duplicate.
          child: ExcludeSemantics(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => to(d.localPosition),
                onHorizontalDragStart: (d) => to(d.localPosition),
                onHorizontalDragUpdate: (d) => to(d.localPosition),
                child: SizedBox(
                  width: AppSize.sliderWidth,
                  height: AppSize.controlButton,
                  child: Center(
                    child: LinearProgressIndicator(
                      value: volume / PlaybackSnapshot.fullVolume,
                      minHeight: AppSize.sliderTrackHeight,
                      backgroundColor: ColorManager.track,
                      valueColor: AlwaysStoppedAnimation(ColorManager.text),
                      borderRadius: BorderRadius.circular(AppRadii.track),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
