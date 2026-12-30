import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:learnflex/core/input/shortcuts_manager.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/services/window_fullscreen.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';

/// The player's keys (SPEC › Keyboard shortcuts), in one place rather than in
/// the screen's state.
///
/// The handler goes to `HardwareKeyboard`, which runs it before the focus tree,
/// so a focused button cannot swallow Space. The focus tree is still handed the
/// same key afterwards, so [onFocusKey] sits on a `FocusScope` above the screen
/// and stops the keys [onKey] ran: otherwise an arrow would also move the focus
/// and Space would also press the focused button. The handler has to be taken
/// off again when the screen goes, which is what [unregister] is for.
///
/// One key, one call on what owns what it changes. Two keys are not that: the
/// pre-watch quiz is read off the analysis the screen holds, and C posts a card
/// through the screen's own line lookup, so both are passed in. F and Escape
/// are the window's, which is asked what it really is before either is obeyed.
class KeyboardShortcuts {
  KeyboardShortcuts({
    required this.context,
    required this.playback,
    required this.subtitles,
    required this.feed,
    required this.controls,
    required this.windowFullscreen,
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

  /// The window's fullscreen, which F turns over and Escape leaves, whichever
  /// screen the player is showing at the time.
  final WindowFullscreen windowFullscreen;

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

  /// The last key [onKey] ran something for.
  KeyEvent? _ran;

  /// For the screen's `FocusScope`: the key [onKey] already ran is handled, so
  /// the focused widget does not act on it too; any other key goes on.
  KeyEventResult onFocusKey(FocusNode _, KeyEvent e) =>
      identical(e, _ran) ? KeyEventResult.handled : KeyEventResult.ignored;

  /// Answers whether the key ran something, so the focus tree does not also act
  /// on it.
  ///
  /// A key down or held counts as activity for the control bar whether or not
  /// it ran something, so it is told about the key before [_run] can turn it
  /// away; a key on its way up does not.
  bool onKey(KeyEvent e) {
    if (e is KeyDownEvent || e is KeyRepeatEvent) controls.onKeyPressed();
    final ran = _run(e);
    if (ran) _ran = e;
    return ran;
  }

  bool _run(KeyEvent e) {
    if (e is KeyUpEvent || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    final key = e.logicalKey;
    final repeat = e is KeyRepeatEvent;
    // The focused node belongs to a Focus inside EditableText, hence the
    // ancestor lookup: while a question is being typed, Escape is the only key
    // of ours, and it leaves the field and the window with it.
    final focused = FocusManager.instance.primaryFocus?.context;
    final typing = focused?.findAncestorStateOfType<EditableTextState>() != null;
    // Escape leaves fullscreen wherever the player stands: at the pre-watch
    // screen, in the middle of a film, and with the ask box being typed in.
    if (key == AppKeys.leave) {
      if (repeat) return false;
      if (typing) FocusManager.instance.primaryFocus!.unfocus();
      unawaited(windowFullscreen.leave());
      return true;
    }
    if (typing) return false;
    if (playback.state.prewatch) {
      final known = switch (key) {
        AppKeys.quizKnown || AppKeys.seekForward => true,
        AppKeys.quizUnknown || AppKeys.seekBack => false,
        _ => null,
      };
      if (known == null || repeat) return false;
      return onQuizAnswer(known);
    }
    final VoidCallback? action = switch (key) {
      AppKeys.seekBack => () => unawaited(playback.seekBy(-seekStep)),
      AppKeys.seekForward => () => unawaited(playback.seekBy(seekStep)),
      AppKeys.offsetEarlier => () => shiftSubtitles(-shiftStepMs),
      AppKeys.offsetLater => () => shiftSubtitles(shiftStepMs),
      // Held keys: the arrows and the brackets keep working, and nothing else
      // does, so a held Space cannot start and stop playback many times over.
      _ when repeat => null,
      AppKeys.playPause => () => unawaited(playback.playOrPause()),
      AppKeys.ask => ask,
      AppKeys.togglePanel => feed.togglePanel,
      AppKeys.fullscreen => () => unawaited(windowFullscreen.toggle()),
      AppKeys.replayLine => replayLine,
      AppKeys.translateLine => onTranslateLine,
      AppKeys.replayLineSlow => () => replayLine(slow: true),
      AppKeys.toggleBlur => subtitles.toggleBlur,
      AppKeys.toggleNativeLine => subtitles.toggleNativeLine,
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
