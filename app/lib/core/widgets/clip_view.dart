import 'dart:async';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/gradient_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/highlighted_line.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Talk to a [ClipView] from outside it: the review screen's Space key
/// turns the clip the card is showing.
class ClipController {
  Object? _owner;
  Future<void> Function()? _toggle;

  void _attach(Object owner, Future<void> Function() toggle) {
    _owner = owner;
    _toggle = toggle;
  }

  void _detach(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _toggle = null;
  }

  /// Pauses a playing clip; plays a paused one, from the start once it ended.
  Future<void> toggle() => _toggle?.call() ?? Future.value();
}

/// A line of a film in its own small player, drawn over the bottom of the
/// picture, with buttons under it to pause, play and repeat the clip. A file
/// that is missing or cannot play shows the line as text.
class ClipView extends StatefulWidget {
  const ClipView({
    super.key,
    required this.path,
    required this.from,
    required this.to,
    required this.sentence,
    required this.term,
    this.playable = true,
    this.active = true,
    this.controller,
  });

  /// The film file to open. Only read when [playable].
  final String path;

  /// Player time where the clip starts and where it stops.
  final Duration from, to;

  final String sentence;
  final String term;

  /// False when the file is known to be gone.
  final bool playable;

  /// False while the screen holding the clip is not the one on show: the
  /// clip pauses instead of playing on unseen, and stays paused until
  /// played again.
  final bool active;

  /// How a screen outside the clip plays and pauses it.
  final ClipController? controller;

  @override
  State<ClipView> createState() => _ClipViewState();
}

class _ClipViewState extends State<ClipView> with WidgetsBindingObserver {
  Player? player;
  VideoController? controller;
  StreamSubscription<Duration>? stopper;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller?._attach(this, toggle);
    if (widget.playable) start();
  }

  @override
  void didUpdateWidget(ClipView old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, widget.controller)) {
      old.controller?._detach(this);
      widget.controller?._attach(this, toggle);
    }
    if (old.active && !widget.active) unawaited(pause());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState != AppLifecycleState.resumed) unawaited(pause());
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
        if (!mounted) return;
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
    if (!widget.active) return;
    await p.play();
  }

  /// Stops the picture moving; the position stays where it stopped.
  Future<void> pause() async {
    await player?.pause();
  }

  /// Pauses a playing clip; else plays on, from the start once it has ended.
  Future<void> toggle() async {
    final p = player;
    if (p == null) return;
    if (p.state.playing) return p.pause();
    final pos = p.state.position;
    if (pos >= widget.to || pos < widget.from) return replay();
    await p.play();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller?._detach(this);
    stopper?.cancel();
    player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playable = widget.playable && controller != null && !failed;
    final clip = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.subtitle),
      child: AspectRatio(
        aspectRatio: 16 / 7,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: AppGradients.clipPlaceholder,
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
                    failed ? context.l10n.cantPlayClip : context.l10n.fileMoved,
                    style: AppTextStyles.mutedAt(AppFontSize.s13_5),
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
                  style: AppTextStyles.onPicture(size: AppFontSize.s16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!playable) return clip;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        clip,
        const SizedBox(height: AppScale.s8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StreamBuilder<bool>(
              stream: player!.stream.playing,
              initialData: player!.state.playing,
              builder: (context, playing) => CtlButton(
                label: playing.data! ? context.l10n.pause : context.l10n.play,
                onPressed: toggle,
                child: Icon(playing.data! ? AppIcons.pause : AppIcons.play),
              ),
            ),
            const SizedBox(width: AppScale.s8),
            CtlButton(
              label: context.l10n.playAgain,
              onPressed: replay,
              child: const Icon(AppIcons.replay),
            ),
          ],
        ),
      ],
    );
  }
}
