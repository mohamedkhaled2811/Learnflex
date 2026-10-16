import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/data/subtitle_file_picker.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

void main() {
  test('the codec is the last dot-segment and the title is the whole name', () {
    final source = externalSourceFor('/films/Movie.en.srt', 'Movie.en.srt');
    expect(source.kind, SubtitleSourceKind.external);
    expect(source.locator, '/films/Movie.en.srt');
    expect(source.codec, 'srt');
    expect(source.title, 'Movie.en.srt');
  });

  test('a picked file is never tagged and never a picture', () {
    final source = externalSourceFor('/films/clip.vtt', 'clip.vtt');
    expect(source.codec, 'vtt');
    expect(source.lang, isNull);
    expect(source.isImageBased, isFalse);
  });

  test('the codec is lower-cased', () {
    expect(externalSourceFor('/films/a.b.ASS', 'a.b.ASS').codec, 'ass');
  });

  test('a name with no dot gives itself as its own codec', () {
    expect(externalSourceFor('/films/subs', 'subs').codec, 'subs');
  });

  test('the same file picked twice is one track', () {
    expect(
      externalSourceFor('/films/clip.vtt', 'clip.vtt'),
      externalSourceFor('/films/clip.vtt', 'clip.vtt'),
    );
  });

  test(
    'the dialog offers the formats the sidecar can read, then everything',
    () {
      expect(subtitleExtensions, ['srt', 'vtt', 'ass', 'ssa', 'sub']);
    },
  );
}
