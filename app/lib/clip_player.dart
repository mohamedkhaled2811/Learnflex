import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'glass.dart';
import 'theme.dart';
import 'vocabulary.dart';

const clipLead = Duration(seconds: 2); // heard before the line starts
const clipTail = Duration(seconds: 1); // so the last word isn't cut off

/// The line a saved word came from, 2 s before it to 1 s after, in its own small player.
/// A missing or unplayable file shows the line as text instead, never an error dialog.
class ClipView extends StatefulWidget {
  const ClipView({super.key, required this.entry});

  final VocabEntry entry;

  @override
  State<ClipView> createState() => _ClipViewState();
}

class _ClipViewState extends State<ClipView> {
  Player? player;
  VideoController? controller;
  StreamSubscription<Duration>? stopper;
  bool failed = false;

  Duration get from {
    final d = widget.entry.start! + widget.entry.offset - clipLead;
    return d.isNegative ? Duration.zero : d;
  }

  Duration get to => widget.entry.end! + widget.entry.offset + clipTail;

  @override
  void initState() {
    super.initState();
    if (widget.entry.canPlay) start();
  }

  Future<void> start() async {
    final p = player = Player();
    controller = VideoController(p);
    try {
      await p.open(Media(widget.entry.mediaPath!), play: false);
      // Seeking before the file is loaded is ignored, so wait for it to have a length.
      await p.stream.duration
          .firstWhere((d) => d > Duration.zero)
          .timeout(const Duration(seconds: 10));
      stopper = p.stream.position.listen((pos) {
        if (pos >= to && p.state.playing) p.pause();
      });
      await replay();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> replay() async {
    final p = player;
    if (p == null) return;
    await p.seek(from);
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
    final e = widget.entry;
    final playable = controller != null && !failed;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: playable
                ? Video(controller: controller!, controls: NoVideoControls)
                : ColoredBox(
                    color: Colors.black26,
                    child: Center(
                      child: Text(
                        failed
                            ? "Can't play this clip"
                            : 'The file has moved or been deleted',
                        style: const TextStyle(color: Tokens.muted),
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        HighlightedLine(sentence: e.sentence, term: e.term),
        if (playable)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: replay,
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: const Text('Play again'),
            ),
          ),
      ],
    );
  }
}

/// The sentence with the saved term in the expression color.
class HighlightedLine extends StatelessWidget {
  const HighlightedLine({
    super.key,
    required this.sentence,
    required this.term,
    this.style = const TextStyle(fontSize: 17),
  });

  final String sentence;
  final String term;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final text = sentence.replaceAll('\n', ' ');
    final at = text.toLowerCase().indexOf(term.toLowerCase());
    if (at < 0) return Text(text, style: style);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            text: text.substring(at, at + term.length),
            style: const TextStyle(
              color: Tokens.expression,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(text: text.substring(at + term.length)),
        ],
      ),
    );
  }
}

Future<void> showClip(BuildContext context, VocabEntry entry) => showDialog(
  context: context,
  barrierColor: Colors.black54,
  builder: (context) => Dialog(
    backgroundColor: Colors.transparent,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: GlassPanel(
        padding: const EdgeInsets.all(18),
        child: ClipView(entry: entry),
      ),
    ),
  ),
);
