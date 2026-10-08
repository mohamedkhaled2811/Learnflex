import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/languages.dart';

Map<String, dynamic> src(String kind, String? lang, {bool image = false}) => {
  'kind': kind,
  'locator': '$kind-$lang',
  'lang': lang,
  'image': image,
};

void main() {
  test('normalizeLang maps MKV tags to two letters', () {
    expect(normalizeLang('eng'), 'en');
    expect(normalizeLang('ger'), 'de');
    expect(normalizeLang('en-US'), 'en');
    expect(normalizeLang(''), isNull);
  });

  test('external in target language beats embedded', () {
    final pick = defaultSource([
      src('embedded', 'eng'),
      src('external', 'ar'),
      src('external', 'en'),
    ], 'en');
    expect(pick!['locator'], 'external-en');
  });

  test('untagged external counts as target, untagged embedded does not', () {
    expect(defaultSource([src('external', null)], 'en'), isNotNull);
    expect(defaultSource([src('embedded', null)], 'en'), isNull);
  });

  test('image-based tracks are never picked', () {
    final pick = defaultSource([
      src('embedded', 'eng', image: true),
      src('embedded', 'eng'),
    ], 'en');
    expect(pick!['image'], isFalse);
    expect(defaultSource([src('embedded', 'eng', image: true)], 'en'), isNull);
  });

  test('speech-recognition subtitles are the last resort', () {
    final whisper = src('whisper', 'en');
    expect(
      defaultSource([whisper, src('embedded', 'eng')], 'en')!['kind'],
      'embedded',
    );
    expect(defaultSource([src('embedded', 'ara'), whisper], 'en'), whisper);
  });
}
