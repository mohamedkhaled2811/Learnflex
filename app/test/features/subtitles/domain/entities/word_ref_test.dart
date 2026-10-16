import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';

void main() {
  test('the key is cue:line:token', () {
    expect(WordRef(42, 1, 3).key, '42:1:3');
  });

  test('the same word is the same ref', () {
    expect(WordRef(42, 1, 3), WordRef(42, 1, 3));
    expect(WordRef(42, 1, 3).hashCode, WordRef(42, 1, 3).hashCode);
  });

  test('another line, or another token, is another word', () {
    expect(WordRef(42, 1, 3), isNot(WordRef(42, 3, 1)));
    expect(WordRef(42, 1, 3), isNot(WordRef(0, 1, 3)));
  });

  test('reading order is the cue, then the line, then the word in it', () {
    final words = [
      const WordRef(2, 0, 0),
      const WordRef(1, 0, 4),
      const WordRef(1, 1, 0),
      const WordRef(0, 0, 0),
    ]..sort();

    expect(words, [
      const WordRef(0, 0, 0),
      const WordRef(1, 0, 4),
      const WordRef(1, 1, 0),
      const WordRef(2, 0, 0),
    ]);
  });

  test('reading order is a position, not text', () {
    // As strings, '10:0:0' would come before '9:0:7'. As positions in a film,
    // cue 9 is heard first.
    final words = [
      const WordRef(9, 0, 7),
      const WordRef(10, 0, 0),
      const WordRef(9, 1, 0),
    ]..sort();

    expect([for (final w in words) w.key], ['9:0:7', '9:1:0', '10:0:0']);
  });
}
