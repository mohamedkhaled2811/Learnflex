import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/subtitles.dart';

Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

Map<String, dynamic> src(String kind, String? lang, {bool image = false}) => {
  'kind': kind,
  'locator': '$kind-$lang',
  'lang': lang,
  'image': image,
};

void main() {
  final cues = [
    Cue(0, s(1), s(3), 'one'),
    Cue(1, s(2), s(6), 'two (overlaps one)'),
    Cue(2, s(7), s(8), 'three'),
  ];

  test('lastStarted finds the latest cue that has begun', () {
    expect(lastStarted(cues, s(0.5)), -1);
    expect(lastStarted(cues, s(1)), 0);
    expect(lastStarted(cues, s(6.5)), 1);
    expect(lastStarted(cues, s(99)), 2);
  });

  test('activeAt returns every cue on screen, in order, end exclusive', () {
    expect(activeAt(cues, s(2.5)).map((c) => c.index), [0, 1]);
    expect(activeAt(cues, s(3)).map((c) => c.index), [1]);
    expect(activeAt(cues, s(6.5)), isEmpty);
    expect(activeAt([], s(1)), isEmpty);
  });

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

  test('defaultSource: external in the target language beats embedded', () {
    final pick = defaultSource([
      src('embedded', 'eng'),
      src('external', 'ar'),
      src('external', 'en'),
    ], 'en');
    expect(pick!['locator'], 'external-en');
  });

  test('defaultSource: an untagged external counts, an untagged one inside does not', () {
    expect(defaultSource([src('external', null)], 'en'), isNotNull);
    expect(defaultSource([src('embedded', null)], 'en'), isNull);
  });

  test('defaultSource: image-based tracks are never picked', () {
    final pick = defaultSource([
      src('embedded', 'eng', image: true),
      src('embedded', 'eng'),
    ], 'en');
    expect(pick!['image'], isFalse);
    expect(defaultSource([src('embedded', 'eng', image: true)], 'en'), isNull);
  });

  test('defaultSource: speech-recognition subtitles are the last resort', () {
    final whisper = src('whisper', 'en');
    expect(
      defaultSource([whisper, src('embedded', 'eng')], 'en')!['kind'],
      'embedded',
    );
    expect(defaultSource([src('embedded', 'ara'), whisper], 'en'), whisper);
  });
}
