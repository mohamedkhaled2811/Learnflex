import 'dart:async';

import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/subtitles/data/transcribe_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';

/// [TranscriptionRepository] over the sidecar's transcription API.
class TranscriptionApiRepository implements TranscriptionRepository {
  TranscriptionApiRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<Result<TranscriptionStarted>> start(String mediaId) => attempt(
    () async => TranscribeStartedDto.fromJson(
      await _sidecar.send('POST', '/transcribe', {'media_id': mediaId}),
    ).toDomain(),
  );

  @override
  Stream<Result<TranscriptionEvent>> events(String mediaId) async* {
    try {
      await for (final event in _sidecar.events(
        '/transcribe/$mediaId/events',
      )) {
        yield Right(TranscribeEventDto.fromJson(event).toDomain());
      }
    } catch (error) {
      yield Left(toFailure(error) ?? UnexpectedFailure(message: '$error'));
    }
  }

  @override
  Future<Result<Unit>> cancel(String mediaId) => attempt(() async {
    await _sidecar.send('POST', '/transcribe/$mediaId/cancel');
    return unit;
  });
}
