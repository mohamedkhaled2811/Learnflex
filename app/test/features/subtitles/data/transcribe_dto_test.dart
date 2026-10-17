import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/data/transcribe_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

const source = {
  'kind': 'whisper',
  'locator': 'm1:en',
  'lang': 'en',
  'codec': 'whisper',
  'title': 'Speech',
};

void main() {
  test('a recognition that had already finished answers with its track', () {
    final started = TranscribeStartedDto.fromJson(const {
      'status': 'done',
      'source': {...source},
    });

    expect(started.toDomain().done, isTrue);
    expect(started.source?.kind, SubtitleSourceKind.whisper);
  });

  test('one just started answers without a track, and the caller listens', () {
    final started = TranscribeStartedDto.fromJson(const {
      'status': 'queued',
    });

    expect(started.toDomain().done, isFalse);
    expect(started.source, isNull);
  });

  group('one event of the recognition', () {
    test('says which step is running and how far along it is', () {
      expect(
        TranscribeEventDto.fromJson(const {
          'type': 'progress',
          'step': 'download',
          'progress': 0.34,
          'seconds_left': 300,
        }),
        isA<TranscribeProgressEventDto>()
            .having((e) => e.step, 'step', 'download')
            .having((e) => e.progress, 'progress', 0.34)
            .having((e) => e.secondsLeft, 'secondsLeft', 300),
      );
    });

    test('carries no estimate for a step that cannot give one', () {
      final event = TranscribeEventDto.fromJson(const {
        'type': 'progress',
        'step': 'download',
        'progress': 0,
        'seconds_left': null,
      });

      expect(event, isA<TranscribeProgressEventDto>());
      expect((event as TranscribeProgressEventDto).secondsLeft, isNull);
    });

    test('brings the track when the recognition finishes', () {
      final event = TranscribeEventDto.fromJson(const {
        'type': 'status',
        'status': 'done',
        'source': {...source},
      });

      expect(event, isA<TranscribeDoneEventDto>());
      expect((event as TranscribeDoneEventDto).source?.locator, 'm1:en');
    });

    test('says why when it cannot finish', () {
      expect(
        TranscribeEventDto.fromJson(const {
          'type': 'status',
          'status': 'failed',
          'error': 'the model could not be downloaded',
        }),
        isA<TranscribeFailedEventDto>().having(
          (e) => e.error,
          'error',
          'the model could not be downloaded',
        ),
      );
    });

    test('has no reason of its own when it failed without one', () {
      final event = TranscribeEventDto.fromJson(const {
        'type': 'status',
        'status': 'failed',
      });

      expect((event as TranscribeFailedEventDto).error, isNull);
    });

    test('says nothing when it was cancelled or was never running', () {
      for (final status in ['cancelled', 'idle']) {
        expect(
          TranscribeEventDto.fromJson({'type': 'status', 'status': status}),
          isA<TranscribeStoppedEventDto>(),
          reason: status,
        );
      }
    });

    test('and nothing when a status is one this app does not know', () {
      expect(
        TranscribeEventDto.fromJson(const {
          'type': 'status',
          'status': 'half-done',
        }),
        isA<TranscribeStoppedEventDto>(),
      );
    });
  });
}