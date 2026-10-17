import 'package:flutter/services.dart';

/// Every key the app listens for, named once (SPEC › Keyboard shortcuts).
///
/// Names follow the action, because that is what a screen asks for. The same key
/// can appear under two names where two screens do different things with it —
/// Space plays and pauses in the player and turns a review card — and both names
/// point at one constant below, so the key itself is written down here once.
abstract final class AppKeys {
  // The keys two screens bind, written once so neither can drift.
  static const _space = LogicalKeyboardKey.space;
  static const _enter = LogicalKeyboardKey.enter;
  static const _escape = LogicalKeyboardKey.escape;

  // The player.
  static const playPause = _space;
  static const seekBack = LogicalKeyboardKey.arrowLeft;
  static const seekForward = LogicalKeyboardKey.arrowRight;
  static const replayLine = LogicalKeyboardKey.keyR;
  static const replayLineSlow = LogicalKeyboardKey.keyS;
  static const translateLine = LogicalKeyboardKey.keyC;
  static const ask = LogicalKeyboardKey.keyA;
  static const toggleBlur = LogicalKeyboardKey.keyB;
  static const toggleNativeLine = LogicalKeyboardKey.keyL;
  static const togglePanel = LogicalKeyboardKey.keyT;
  static const fullscreen = LogicalKeyboardKey.keyF;
  static const offsetEarlier = LogicalKeyboardKey.bracketLeft;
  static const offsetLater = LogicalKeyboardKey.bracketRight;

  /// Leaves the field being typed in, or fullscreen when the screen is in it.
  static const leave = _escape;

  // The pre-watch quiz: K knows the word, D does not.
  static const quizKnown = LogicalKeyboardKey.keyK;
  static const quizUnknown = LogicalKeyboardKey.keyD;

  // The review screen: Space or Enter turns the card, and 1–4 grade it.
  static const reveal = _space;
  static const revealAlt = _enter;

  /// The grade keys, in the order the grades are offered.
  static const grades = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
  ];

  // A card in a grid opens on Enter or Space.
  static const openCard = _enter;
  static const openCardAlt = _space;
}
