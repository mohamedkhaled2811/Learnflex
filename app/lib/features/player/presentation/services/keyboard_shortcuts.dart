import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';

/// The player's keys (SPEC › Keyboard shortcuts), in one place rather than in
/// the screen's state.
///
/// The handler goes to `HardwareKeyboard`, which runs it before the focus tree,
/// so a focused button cannot swallow Space. It has to be taken off again when
/// the screen goes, which is what [unregister] is for.
///
/// One key, one call on the cubit that owns what it changes. Two keys are not
/// that: the pre-watch quiz is read off the analysis the screen holds, and C
/// posts a card through the screen's own line lookup, so both are passed in.
class KeyboardShortcuts {
  KeyboardShortcuts({
    required this.context,
    required this.playback,
    required this.subtitles,
    required this.feed,
    required this.controls,
    required this.onQuizAnswer,
    required this.onTranslateLine,
  });

  /// Read only for `ModalRoute.of`, which is asked on each key rather than here:
  /// a screen can be pushed over, or become current again, while it stands.
  final BuildContext context;

  final PlaybackCubit playback;
  final SubtitlesCubit subtitles;
  final FeedCubit feed;
  final ControlsCubit controls;

  /// K and D, or the arrows, on the pre-watch screen: answer the next quiz card
  /// with [known]. Answers false when there is no card left to answer, so the
  /// key is not swallowed.
  final bool Function(bool known) onQuizAnswer;

  /// C: the card for the line being heard.
  final VoidCallback onTranslateLine;

  /// How far the arrow keys move playback.
  static const seekStep = Duration(seconds: 5);

  /// How far `[` and `]` move the cues, in milliseconds.
  static const shiftStepMs = 100;

  void register() => HardwareKeyboard.instance.addHandler(onKey);

  void unregister() => HardwareKeyboard.instance.removeHandler(onKey);

  /// Answers whether the key ran something, so the focus tree does not also act
  /// on it.
  bool onKey(KeyEvent e) {
    if (e is KeyUpEvent || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    final key = e.logicalKey;
    // The focused node belongs to a Focus inside EditableText, hence the
    // ancestor lookup: while a question is being typed, Escape is the only key
    // of ours.
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused?.findAncestorStateOfType<EditableTextState>() != null) {
      if (key != LogicalKeyboardKey.escape) return false;
      FocusManager.instance.primaryFocus!.unfocus();
      return true;
    }
    final repeat = e is KeyRepeatEvent;
    if (playback.state.prewatch) {
      final known = switch (key) {
        LogicalKeyboardKey.keyK || LogicalKeyboardKey.arrowRight => true,
        LogicalKeyboardKey.keyD || LogicalKeyboardKey.arrowLeft => false,
        _ => null,
      };
      if (known == null || repeat) return false;
      return onQuizAnswer(known);
    }
    final VoidCallback? action = switch (key) {
      LogicalKeyboardKey.arrowLeft => () =>
        unawaited(playback.seekBy(-seekStep)),
      LogicalKeyboardKey.arrowRight => () => unawaited(playback.seekBy(seekStep)),
      LogicalKeyboardKey.bracketLeft => () => shiftSubtitles(-shiftStepMs),
      LogicalKeyboardKey.bracketRight => () => shiftSubtitles(shiftStepMs),
      // Held keys: the arrows and the brackets keep working, and nothing else
      // does, so a held Space cannot start and stop playback many times over.
      _ when repeat => null,
      LogicalKeyboardKey.space => () => unawaited(playback.playOrPause()),
      LogicalKeyboardKey.keyA => ask,
      LogicalKeyboardKey.keyT => feed.togglePanel,
      LogicalKeyboardKey.keyF => () => unawaited(controls.toggleFullscreen()),
      LogicalKeyboardKey.keyR => replayLine,
      LogicalKeyboardKey.keyC => onTranslateLine,
      LogicalKeyboardKey.keyS => () => replayLine(slow: true),
      LogicalKeyboardKey.keyB => subtitles.toggleBlur,
      LogicalKeyboardKey.keyL => subtitles.toggleNativeLine,
      LogicalKeyboardKey.escape => () => unawaited(controls.leaveFullscreen()),
      _ => null,
    };
    action?.call();
    return action != null;
  }

  /// R and S: back to the start of the line being heard, or of the last one,
  /// optionally at three-quarter speed.
  void replayLine({bool slow = false}) => playback.replayLine(
    cues: subtitles.state.cues,
    offset: subtitles.state.offset,
    slow: slow,
  );

  /// `[` and `]`: move the cues by so many milliseconds — the delta, not the
  /// new total.
  void shiftSubtitles(int ms) => unawaited(
    subtitles.shiftOffset(ms, mediaId: playback.state.session?.mediaId),
  );

  /// A: pause, open the panel, put the caret in the ask box.
  void ask() {
    unawaited(playback.pause());
    feed.focusAskBox();
  }
}
