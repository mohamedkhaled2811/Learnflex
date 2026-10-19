import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/data/subtitle_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

void main() {
  group('a subtitle load update', () {
    test('carries the source id and its lines', () {
      final loaded = SubtitleLoadUpdateDto.fromJson({
        'source_id': 7,
        'cues': [
          {'index': 0, 'start_ms': 0, 'end_ms': 1000, 'text': 'line 0'},
          {'index': 1, 'start_ms': 1000, 'end_ms': 2000, 'text': 'line 1'},
        ],
      });

      expect(loaded.sourceId, 7);
      expect(loaded.cues, [
        const Cue(0, Duration.zero, Duration(milliseconds: 1000), 'line 0'),
        const Cue(
          1,
          Duration(milliseconds: 1000),
          Duration(milliseconds: 2000),
          'line 1',
        ),
      ]);
      expect(loaded.toDomain().sourceId, 7);
      expect(loaded.toDomain().cues, loaded.cues);
    });

    test('a partial answer reports progress and read coverage', () {
      final reading = SubtitleLoadUpdateDto.fromJson(const {
        'source_id': null,
        'cues': <dynamic>[],
        'ready': false,
        'progress': 0.4,
        'read_through_ms': 45_000,
      }).toDomain();

      expect(reading.isComplete, isFalse);
      expect(reading.sourceId, isNull);
      expect(reading.progress, 0.4);
      expect(reading.readThrough, const Duration(seconds: 45));
    });

    test('a whole answer is complete without saying so', () {
      final whole = SubtitleLoadUpdateDto.fromJson(const {
        'source_id': 9,
        'cues': <dynamic>[],
      }).toDomain();

      expect(whole.isComplete, isTrue);
      expect(whole.progress, 1);
    });

    test('a line is read into the durations a player asks for', () {
      final cue = CueDto.fromJson(const {
        'index': 4,
        'start_ms': 1500,
        'end_ms': 2750,
        'text': 'a line',
      }).toDomain();

      expect(cue.index, 4);
      expect(cue.start, const Duration(milliseconds: 1500));
      expect(cue.end, const Duration(milliseconds: 2750));
      expect(cue.text, 'a line');
    });
  });

  group('a subtitle track', () {
    test('is read from the wire keys, picture tracks included', () {
      final source = SubtitleSourceDto.fromJson(const {
        'kind': 'embedded',
        'locator': '2',
        'lang': 'eng',
        'codec': 'subrip',
        'title': 'English',
        'image': true,
        'default': true,
        'forced': true,
        'hearing_impaired': true,
      }).toDomain();

      expect(source.kind, SubtitleSourceKind.embedded);
      expect(source.locator, '2');
      expect(source.lang, 'eng');
      expect(source.codec, 'subrip');
      expect(source.title, 'English');
      // The wire says 'image'; the app says what the track is.
      expect(source.isImageBased, isTrue);
      expect(source.isDefault, isTrue);
      expect(source.isForced, isTrue);
      expect(source.isHearingImpaired, isTrue);
    });

    test('with no kind named is a file beside the film', () {
      final source = SubtitleSourceDto.fromJson(const {
        'locator': '/films/one.en.srt',
        'lang': 'en',
      }).toDomain();

      expect(source.kind, SubtitleSourceKind.external);
      expect(source.isImageBased, isFalse);
      expect(source.codec, isNull);
      expect(source.title, isNull);
    });
  });
}
