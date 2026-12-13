import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/library/presentation/library_labels.dart';

void main() {
  group('splitVideoTitle', () {
    test('a dotted filename splits its technical suffix off', () {
      final parts = splitVideoTitle(
        'Show.S01E02.Title.2160p.WEB-DL.DDP5.1.H.265-GROUP',
      );

      expect(parts.primary, 'Show.S01E02.Title');
      expect(parts.secondary, '2160p WEB-DL DDP5.1 H.265-GROUP');
    });

    test('a spaced title splits its technical suffix off', () {
      final parts = splitVideoTitle(
        'Show 2025 S05E02 Chapter Two 1080p NF WEB-DL DDP5.1 H.264-GROUP',
      );

      expect(parts.primary, 'Show 2025 S05E02 Chapter Two');
      expect(parts.secondary, '1080p NF WEB-DL DDP5.1 H.264-GROUP');
    });

    test('adjacent episodes keep different primaries', () {
      final first = splitVideoTitle(
        'The.Great.Show.S01E01.The.Beginning.2160p.WEB-DL.H.265-GROUP',
      );
      final second = splitVideoTitle(
        'The.Great.Show.S01E02.The.Continuation.2160p.WEB-DL.H.265-GROUP',
      );

      expect(first.primary, isNot(second.primary));
      expect(first.secondary, second.secondary);
    });

    test('a title with no technical tokens stays whole', () {
      final parts = splitVideoTitle('S01E04');

      expect(parts.primary, 'S01E04');
      expect(parts.secondary, isNull);
    });

    test('a title of ordinary words stays whole', () {
      final parts = splitVideoTitle('Chapter Two');

      expect(parts.primary, 'Chapter Two');
      expect(parts.secondary, isNull);
    });

    test('a dotted title of ordinary words stays whole', () {
      final parts = splitVideoTitle('The.Great.Show');

      expect(parts.primary, 'The.Great.Show');
      expect(parts.secondary, isNull);
    });

    test('one strong token carries the split', () {
      final parts = splitVideoTitle('Show.S01E02.2160p');

      expect(parts.primary, 'Show.S01E02');
      expect(parts.secondary, '2160p');
    });

    test('one weak token alone does not split', () {
      final parts = splitVideoTitle('Movie 2025');

      expect(parts.primary, 'Movie 2025');
      expect(parts.secondary, isNull);
    });

    test('two weak tokens together split', () {
      final parts = splitVideoTitle('Movie.2025.HDR');

      expect(parts.primary, 'Movie');
      expect(parts.secondary, '2025 HDR');
    });

    test('a hyphenated word is not a release group', () {
      final parts = splitVideoTitle('Spider-Man');

      expect(parts.primary, 'Spider-Man');
      expect(parts.secondary, isNull);
    });

    test('a title that is only technical tokens stays whole', () {
      final parts = splitVideoTitle('1080p WEB-DL');

      expect(parts.primary, '1080p WEB-DL');
      expect(parts.secondary, isNull);
    });

    test('a raw filename drops its extension before splitting', () {
      final parts = splitVideoTitle('Show.S01E02.Title.2160p.WEB-DL.mkv');

      expect(parts.primary, 'Show.S01E02.Title');
      expect(parts.secondary, '2160p WEB-DL');
    });

    test('a raw mpg or mpeg filename drops its extension before splitting', () {
      final mpg = splitVideoTitle('Movie.2025.2160p.WEB-DL.mpg');
      final mpeg = splitVideoTitle('Movie.2025.2160p.WEB-DL.mpeg');

      expect(mpg.primary, 'Movie');
      expect(mpg.secondary, '2025 2160p WEB-DL');
      expect(mpeg.primary, 'Movie');
      expect(mpeg.secondary, '2025 2160p WEB-DL');
    });

    test('an empty title stays empty', () {
      final parts = splitVideoTitle('  ');

      expect(parts.primary, '');
      expect(parts.secondary, isNull);
    });

    test('a bracketed group tag splits off with the suffix', () {
      final parts = splitVideoTitle(
        'Movie.2025.2160p.WEB-DL.HDR10+[Group Tag]',
      );

      expect(parts.primary, 'Movie');
      expect(parts.secondary, contains('[Group Tag]'));
    });

    test('spaced codec spellings merge before splitting', () {
      final parts = splitVideoTitle(
        'Show S01E02 Episode Title 2160p ATVP WEB-DL DDP5 1 Atmos DV HDR '
        'H 265-FLUX',
      );

      expect(parts.primary, 'Show S01E02 Episode Title');
      expect(parts.secondary, contains('DDP5.1'));
      expect(parts.secondary, contains('H.265-FLUX'));
      expect(parts.secondary, contains('ATVP'));
    });

    test('a language and group run splits after the episode name', () {
      final parts = splitVideoTitle(
        'Show.S01E05.Episode.Name.ITA.ENG.2160p.NF.WEB-DL.DDP5.1.Atmos.DV.'
        'HDR.H.265-MeM.GP',
      );

      expect(parts.primary, 'Show.S01E05.Episode.Name');
      expect(parts.secondary, startsWith('ITA'));
    });

    test('a sequel number before the year stays in the primary', () {
      final parts = splitVideoTitle('Toy.Story.5.2026.2160p.WEB-DL');

      expect(parts.primary, 'Toy.Story.5');
    });

    test('an It title is not the iT service tag', () {
      final parts = splitVideoTitle('It.2025.2160p.WEB-DL');

      expect(parts.primary, 'It');
    });

    test('an exact-case iT tag splits off', () {
      final parts = splitVideoTitle('Movie.2026.iT.WEB-DL');

      expect(parts.primary, 'Movie');
      expect(parts.secondary, contains('iT'));
    });
  });
}
