import 'package:equatable/equatable.dart';

/// One subtitle line as the sidecar returns it (SPEC › Cue structure).
class Cue extends Equatable {
  const Cue(this.index, this.start, this.end, this.text);

  factory Cue.fromJson(Map<String, dynamic> j) => Cue(
    j['index'] as int,
    Duration(milliseconds: j['start_ms'] as int),
    Duration(milliseconds: j['end_ms'] as int),
    j['text'] as String,
  );

  final int index;
  final Duration start;
  final Duration end;
  final String text;

  /// Two cues are the same line when they say the same thing over the same span,
  /// so a list of them compares by what it holds.
  @override
  List<Object?> get props => [index, start, end, text];
}

/// Index of the last cue that starts at or before [t], or -1. Cues are sorted by start.
int lastStarted(List<Cue> cues, Duration t) {
  var lo = 0, hi = cues.length; // first cue starting after t
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (cues[mid].start <= t) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo - 1;
}

/// Cues on screen at [t], in start order. Usually one; ASS files can overlap.
List<Cue> activeAt(List<Cue> cues, Duration t) {
  final active = <Cue>[];
  // ponytail: looks back 8 cues for overlaps; a line still showing behind 8 newer ones is missed.
  for (var i = lastStarted(cues, t); i >= 0 && active.length < 8; i--) {
    if (cues[i].end > t) active.insert(0, cues[i]);
    if (t - cues[i].start > const Duration(minutes: 1)) break;
  }
  return active;
}
