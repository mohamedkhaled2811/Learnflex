import 'dart:async';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/highlighted_line.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// A line of a film in its own small player, drawn over the bottom of the
/// picture. A file that is missing or cannot play shows the line as text.
class ClipView extends StatefulWidget {
  const ClipView({
    super.key,
    required this.path,
    required this.from,
    required this.to,
    required this.sentence,
    required this.term,
    this.playable = true,
  });

  /// The film file to open. Only read when [playable].
  final String path;

  /// Player time where the clip starts and where it stops.
  final Duration from, to;

  final String sentence;
  final String term;

  /// False when the file is known to be gone.
  final bool playable;

  @override
  State<ClipView> createState() => _ClipViewState();
}

class _ClipViewState extends State<ClipView> {
  Player? player;
  VideoController? controller;
  StreamSubscription<Duration>? stopper;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.playable) start();
  }

  Future<void> start() async {
    final p = player = Player();
    controller = VideoController(p);
    try {
      await p.open(Media(widget.path), play: false);
      await p.stream.duration
          .firstWhere((d) => d > Duration.zero)
          .timeout(const Duration(seconds: 10));
      stopper = p.stream.position.listen((pos) {
        if (pos >= widget.to && p.state.playing) p.pause();
      });
      await replay();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> replay() async {
    final p = player;
    if (p == null) return;
    await p.seek(widget.from);
    await p.play();
  }

  @override
  void dispose() {
    stopper?.cancel();
    player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playable = widget.playable && controller != null && !failed;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.subtitle),
      child: AspectRatio(
        aspectRatio: 16 / 7,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                ColorManager.clipPlaceholderStart,
                ColorManager.clipPlaceholderEnd,
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (playable)
                Video(controller: controller!, controls: NoVideoControls)
              else
                Align(
                  alignment: const Alignment(0, -.3),
                  child: Text(
                    failed
                        ? "Can't play this clip"
                        : 'The file has moved or been deleted',
                    style: const TextStyle(
                      color: ColorManager.muted,
                      fontSize: AppFontSize.s13_5,
                    ),
                  ),
                ),
              Positioned(
                left: AppScale.s16,
                right: AppScale.s16,
                bottom: AppScale.s12,
                child: HighlightedLine(
                  sentence: '"${widget.sentence}"',
                  term: widget.term,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: AppFontSize.s16,
                    color: ColorManager.white,
                    shadows: [Shadow(blurRadius: 6)],
                  ),
                ),
              ),
              if (playable)
                Positioned(
                  top: AppScale.s8,
                  right: AppScale.s8,
                  child: CtlButton(
                    label: 'Play again',
                    onPressed: replay,
                    background: ColorManager.scrimSoft,
                    child: const Icon(Icons.replay_rounded, size: AppScale.s18),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
