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
