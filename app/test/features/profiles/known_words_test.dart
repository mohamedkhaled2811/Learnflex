import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/profiles/domain/known_words.dart';

void main() {
  test(
    'word lists: pasted text splits on commas, files keep the first column',
    () {
      expect(wordsFrom('go, house\n\n  cat \nrun,'), [
        'go',
        'house',
        'cat',
        'run',
      ]);
      expect(
        wordsFrom('word,count\ngo,120\nhouse;7\ncat\t3', firstColumn: true),
        ['word', 'go', 'house', 'cat'],
      );
    },
  );

  test('a higher level starts with at least as many known words', () {
    final counts = knownWordsByLevel.values.toList();
    for (var i = 1; i < counts.length; i++) {
      expect(counts[i], greaterThanOrEqualTo(counts[i - 1]));
    }
  });
}
