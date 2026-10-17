import 'package:learnflex/features/subtitles/data/subtitle_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';

/// `POST /transcribe`, and the `POST /transcribe/{id}/events` stream beside it.
///
/// Like [MediaOpenDto] these live in the subtitles feature: what they carry is
/// a track, or the news that one was made. Starting an answer is the one case
/// where the track comes back in the first response instead of on the stream —
/// a film recognised in an earlier session is already done — so the started DTO
/// holds the track too, rather than leaving the caller to look for it.

class TranscribeStartedDto {
  const TranscribeStartedDto({required this.status, this.source});

  factory TranscribeStartedDto.fromJson(Map<String, dynamic> json) =>
      TranscribeStartedDto(
        status: json['status'] as String,
        source: switch (json['source']) {
          final Map<String, dynamic> source =>
            SubtitleSourceDto.fromJson(source).toDomain(),
          _ => null,
        },
      );

  final String status;

  /// The track, when the recognition had already finished.
  final SubtitleSource? source;

  TranscriptionStarted toDomain() =>
      TranscriptionStarted(done: status == 'done', source: source);
}

/// One line of the transcription stream.
///
/// Four kinds, and they are told apart by what is on the line rather than by
/// guessing: progress while a step runs, a track when it finishes, a reason when
/// it cannot, and nothing when it was cancelled or was never running.
sealed class TranscribeEventDto {
  const TranscribeEventDto();

  factory TranscribeEventDto.fromJson(Map<String, dynamic> json) =>
      switch (json['type']) {
        'progress' => TranscribeProgressEventDto(
          step: json['step'] as String,
          progress: (json['progress'] as num).toDouble(),
          secondsLeft: json['seconds_left'] as int?,
        ),
        _ => switch (json['status']) {
          'done' => TranscribeDoneEventDto(
            switch (json['source']) {
              final Map<String, dynamic> source =>
                SubtitleSourceDto.fromJson(source).toDomain(),
              _ => null,
            },
          ),
          'failed' => TranscribeFailedEventDto(json['error'] as String?),
          // Cancelled, or idle for this file: nothing was running either way.
          _ => const TranscribeStoppedEventDto(),
        },
      };

  TranscriptionEvent toDomain();
}

/// A step is running.
final class TranscribeProgressEventDto extends TranscribeEventDto {
  const TranscribeProgressEventDto({
    required this.step,
    required this.progress,
    this.secondsLeft,
  });

  /// `download` the first time a model size is used, `recognize` after it.
  final String step;

  final double progress;

  /// Null when the step cannot say — there is no estimate for a download.
  final int? secondsLeft;

  @override
  TranscriptionProgress toDomain() => TranscriptionProgress(
    step: TranscriptionStep.fromWire(step),
    progress: progress,
    secondsLeft: secondsLeft,
  );
}

/// The recognition finished and made a track.
final class TranscribeDoneEventDto extends TranscribeEventDto {
  const TranscribeDoneEventDto(this.source);

  /// Null only if the sidecar said it was done without saying which track,
  /// which it does not do; reading it as "finished, nothing to load" beats
  /// failing on the cast.
  final SubtitleSource? source;

  @override
  TranscriptionSucceeded toDomain() => TranscriptionSucceeded(source);
}

/// The recognition could not finish.
final class TranscribeFailedEventDto extends TranscribeEventDto {
  const TranscribeFailedEventDto(this.error);

  /// Null when the sidecar failed without saying why.
  final String? error;

  @override
  TranscriptionFailed toDomain() => TranscriptionFailed(error);
}

/// Nothing is running for this file.
final class TranscribeStoppedEventDto extends TranscribeEventDto {
  const TranscribeStoppedEventDto();

  @override
  TranscriptionStopped toDomain() => const TranscriptionStopped();
}