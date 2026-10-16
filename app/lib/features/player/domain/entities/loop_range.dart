import 'package:equatable/equatable.dart';

/// Where an A-B loop starts and ends, in player time (SPEC › Video playback).
/// Either end may be unset: A alone says the learner has marked the start.
///
/// [keyNext] is mpv's own `l` key, which is what the control bar's button does —
/// first press sets A, second sets B, third clears both. A second mark before
/// the first in time is the same loop the other way round, so the two are put
/// back in order.
class LoopRange extends Equatable {
  const LoopRange({this.a, this.b});

  /// Looping nothing, which is where a file starts and where opening the next
  /// one returns to, because the engine keeps its own loop across files.
  static const none = LoopRange();

  final Duration? a;
  final Duration? b;

  bool get isSet => a != null || b != null;

  /// The loop one press further along, with [position] as the mark being set.
  LoopRange keyNext(Duration position) {
    final start = a;
    final end = b;
    if (start == null) return LoopRange(a: position);
    if (end == null) {
      return position < start
          ? LoopRange(a: position, b: start)
          : LoopRange(a: start, b: position);
    }
    return none;
  }

  /// Both ends in time order, or null while one of them is still missing.
  (Duration, Duration)? get span {
    final start = a;
    final end = b;
    return start == null || end == null ? null : (start, end);
  }

  @override
  List<Object?> get props => [a, b];
}
