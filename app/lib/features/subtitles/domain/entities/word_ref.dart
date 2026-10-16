import 'package:equatable/equatable.dart';

/// One word of one line of one cue — what shift+click picks, and what the
/// overlay paints as selected.
class WordRef extends Equatable {
  const WordRef(this.cueIndex, this.line, this.token);

  /// The cue the word was heard in, [line] which line of that cue's text, and
  /// [token] which word of that line.
  final int cueIndex, line, token;

  /// The word as `cue:line:token`, the key the selection is stored under.
  String get key => '$cueIndex:$line:$token';

  @override
  List<Object?> get props => [cueIndex, line, token];
}
