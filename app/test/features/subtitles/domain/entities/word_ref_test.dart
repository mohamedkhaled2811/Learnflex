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
}
