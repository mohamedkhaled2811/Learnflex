import 'package:equatable/equatable.dart';

/// One word of one line of one cue — what shift+click picks, and what the
/// overlay paints as selected.
class WordRef extends Equatable implements Comparable<WordRef> {
  const WordRef(this.cueIndex, this.line, this.token);

  /// The cue the word was heard in, [line] which line of that cue's text, and
  /// [token] which word of that line.
  final int cueIndex, line, token;

  /// The word as `cue:line:token`, the key the selection is stored under.
  String get key => '$cueIndex:$line:$token';

  /// Reading order: the cue it was heard in, then the line of it, then the word's
  /// place in that line. The fields that name a word are also what puts one before
  /// another, so the two cannot disagree.
  @override
  int compareTo(WordRef other) {
    if (cueIndex != other.cueIndex) return cueIndex - other.cueIndex;
    if (line != other.line) return line - other.line;
    return token - other.token;
  }

  @override
  List<Object?> get props => [cueIndex, line, token];
}
