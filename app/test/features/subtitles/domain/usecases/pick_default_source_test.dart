import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/usecases/pick_default_source.dart';

SubtitleSource src(
  SubtitleSourceKind kind,
  String? lang, {
  bool image = false,
  bool isDefault = false,
  bool isForced = false,
  bool isHearingImpaired = false,
  String? title,
}) => SubtitleSource(
  kind: kind,
  locator: '${kind.name}-$lang-${title ?? ''}',
  lang: lang,
  title: title,
  isImageBased: image,
  isDefault: isDefault,
  isForced: isForced,
  isHearingImpaired: isHearingImpaired,
);

void main() {
  const pick = PickDefaultSource();

  test(
    'the main line is the target language, the second line the learner’s own',
    () {
      final english = src(SubtitleSourceKind.external, 'en');
      final arabic = src(SubtitleSourceKind.external, 'ar');

      final lines = pick([arabic, english], targetLang: 'en', nativeLang: 'ar');

      expect(lines.main, english);
      expect(lines.native, arabic);
    },
  );

  test('the second line is picked from what the first one did not take', () {
    // Only one English track exists, so the second line has nothing to say in
    // the learner's own language rather than repeating the main line.
    final only = src(SubtitleSourceKind.external, 'en');

    final lines = pick([only], targetLang: 'en', nativeLang: 'en');

    expect(lines.main, only);
    expect(lines.native, isNull);
  });

  test('falls back to the native language, then any readable language', () {
    final arabic = src(SubtitleSourceKind.embedded, 'ara');
    final lines = pick([arabic], targetLang: 'en', nativeLang: 'ar');
    expect(lines.main, arabic);

    final japanese = src(SubtitleSourceKind.embedded, 'jpn');
    final otherLines = pick([japanese], targetLang: 'en', nativeLang: 'ar');
    expect(otherLines.main, japanese);
  });

  test(
    'chooses readable SDH text instead of unsupported picture subtitles',
    () {
      final pgs = src(
        SubtitleSourceKind.embedded,
        'eng',
        image: true,
        title: 'English',
      );
      final sdhText = src(
        SubtitleSourceKind.external,
        'eng',
        title: 'English SDH',
        isHearingImpaired: true,
      );

      final lines = pick([pgs, sdhText], targetLang: 'en', nativeLang: 'ar');

      expect(lines.main, sdhText);
    },
  );

  test('uses the selected audio locale to break subtitle-language ties', () {
    final us = src(SubtitleSourceKind.embedded, 'en-US');
    final gb = src(SubtitleSourceKind.embedded, 'en-GB', isDefault: true);

    final lines = pick(
      [gb, us],
      targetLang: 'en',
      nativeLang: 'ar',
      audioLanguage: 'en-US',
    );

    expect(lines.main, us);
  });

  test(
    'prefers full dialogue text over forced, SDH, commentary and default flags',
    () {
      final regular = src(SubtitleSourceKind.embedded, 'eng', title: 'English');
      final forced = src(
        SubtitleSourceKind.embedded,
        'eng',
        title: 'English Forced',
        isForced: true,
        isDefault: true,
      );
      final sdh = src(
        SubtitleSourceKind.embedded,
        'eng',
        title: 'English SDH',
        isHearingImpaired: true,
        isDefault: true,
      );
      final commentary = src(
        SubtitleSourceKind.embedded,
        'eng',
        title: 'English Commentary',
      );

      final lines = pick(
        [forced, sdh, commentary, regular],
        targetLang: 'en',
        nativeLang: 'ar',
      );

      expect(lines.main, regular);
    },
  );

  test('an untagged file counts for the main line but not for the second', () {
    final untagged = src(SubtitleSourceKind.external, null);

    final forMain = pick([untagged], targetLang: 'en', nativeLang: 'ar');
    expect(forMain.main, untagged);

    final forNative = pick(
      [src(SubtitleSourceKind.external, 'en'), untagged],
      targetLang: 'en',
      nativeLang: 'ar',
    );
    expect(forNative.main, src(SubtitleSourceKind.external, 'en'));
    expect(forNative.native, isNull);
  });

  test('neither line is ever a picture track', () {
    final lines = pick(
      [
        src(SubtitleSourceKind.embedded, 'en', image: true),
        src(SubtitleSourceKind.embedded, 'ar', image: true),
      ],
      targetLang: 'en',
      nativeLang: 'ar',
    );

    expect(lines.main, isNull);
    expect(lines.native, isNull);
  });

  test('a film with nothing to play has no lines at all', () {
    final lines = pick(const [], targetLang: 'en', nativeLang: 'ar');

    expect(lines.main, isNull);
    expect(lines.native, isNull);
  });

  test('the learner’s language is read however the film tags its own', () {
    final lines = pick(
      [
        src(SubtitleSourceKind.embedded, 'eng'),
        src(SubtitleSourceKind.embedded, 'ara'),
      ],
      targetLang: 'en',
      nativeLang: 'ar',
    );

    expect(lines.main?.lang, 'eng');
    expect(lines.native?.lang, 'ara');
  });
}
