import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_token.dart';

void main() {
  test('tokenize keeps contractions and hyphenated words whole', () {
    final t = tokenize("I can't believe—you pulled it off, well-known!");
    expect(t.where((x) => x.word).map((x) => x.text), [
      'I',
      "can't",
      'believe',
      'you',
      'pulled',
      'it',
      'off',
      'well-known',
    ]);
    expect(
      t.map((x) => x.text).join(),
      "I can't believe—you pulled it off, well-known!",
    );
  });

  test('tokenize handles Arabic', () {
    final words = tokenize('مرحبا، كيف حالك؟').where((x) => x.word);
    expect(words.map((x) => x.text), ['مرحبا', 'كيف', 'حالك']);
  });

  test('a number inside a line is one word', () {
    final t = tokenize('Room 101 — 2 nights');
    expect(t.where((x) => x.word).map((x) => x.text), [
      'Room',
      '101',
      '2',
      'nights',
    ]);
    expect(t.map((x) => x.text).join(), 'Room 101 — 2 nights');
  });

  test('a line with no words is one gap', () {
    final t = tokenize('— …');
    expect(t, hasLength(1));
    expect(t.single.word, isFalse);
    expect(t.single.text, '— …');
  });
}
