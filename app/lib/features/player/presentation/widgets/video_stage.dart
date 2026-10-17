import 'package:flutter/material.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// The picture itself, and the placeholder that stands in before a file is open.
///
/// The engine draws neither subtitles nor controls of its own: the app draws an
/// overlay where every word is clickable and its own control bar, so what is left
/// here is the frames.
class VideoStage extends StatelessWidget {
  const VideoStage({
    super.key,
    required this.controller,
    required this.rotate,
    required this.opened,
    required this.onPick,
  });

  final VideoController controller;

  /// Clockwise degrees the picture has to be turned. The app turns it rather
  /// than the engine: libmpv 0.34's CPU output path asserts on rotated frames.
  final int rotate;

  /// A file is open.
  final bool opened;

  final VoidCallback onPick;

  /// The degrees one quarter turn is, which is what the picture is turned by.
  static const _degreesPerQuarterTurn = 90;

  @override
  Widget build(BuildContext context) => opened
      ? RotatedBox(
          quarterTurns: rotate ~/ _degreesPerQuarterTurn,
          child: Video(
            controller: controller,
            controls: NoVideoControls,
            subtitleViewConfiguration: const SubtitleViewConfiguration(
              visible: false,
            ),
          ),
        )
      : Center(
          child: FilledButton(
            onPressed: onPick,
            child: Text(context.l10n.openVideo),
          ),
        );
}
