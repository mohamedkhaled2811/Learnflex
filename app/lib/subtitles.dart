import 'package:learnflex/core/strings/languages_manager.dart';

/// One subtitle line as the sidecar returns it (SPEC › Cue structure).
class Cue {
  Cue(this.index, this.start, this.end, this.text);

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

/// A cue line split into words (clickable) and the text between them.
typedef Token = ({String text, bool word});

final _word = RegExp(
  r"[\p{L}\p{M}\p{N}]+(?:['’-][\p{L}\p{M}\p{N}]+)*",
  unicode: true,
);

List<Token> tokenize(String line) {
  final out = <Token>[];
  var at = 0;
  for (final m in _word.allMatches(line)) {
    if (m.start > at) out.add((text: line.substring(at, m.start), word: false));
    out.add((text: m[0]!, word: true));
    at = m.end;
  }
  if (at < line.length) out.add((text: line.substring(at), word: false));
  return out;
}

/// True when the first letter is from a right-to-left script (Arabic, Hebrew, Persian…).
bool isRtlText(String s) {
  // Latin with accents, or Hebrew through Arabic Extended-A.
  final first = RegExp(r'[A-Za-z\u00C0-\u024F\u0590-\u08FF]').firstMatch(s);
  return first != null && first[0]!.codeUnitAt(0) >= 0x0590;
}

/// SPEC › Subtitle pipeline order: an external file in the target language (or with
/// no language in its name, when [untaggedCounts]), then an embedded text track in it,
/// then subtitles made earlier by speech recognition.
Map<String, dynamic>? defaultSource(
  List<Map<String, dynamic>> sources,
  String target, {
  bool untaggedCounts = true,
}) {
  bool fits(Map<String, dynamic> s, {required bool untaggedOk}) =>
      s['image'] != true &&
      (Languages.normalize(s['lang'] as String?) == target ||
          (untaggedOk && s['lang'] == null));
  for (final s in sources) {
    if (s['kind'] == 'external' && fits(s, untaggedOk: untaggedCounts)) {
      return s;
    }
  }
  for (final kind in ['embedded', 'whisper']) {
    for (final s in sources) {
      if (s['kind'] == kind && fits(s, untaggedOk: false)) return s;
    }
  }
  return null;
}
