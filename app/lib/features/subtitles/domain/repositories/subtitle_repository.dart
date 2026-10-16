import 'package:equatable/equatable.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// What loading a source answers: the sidecar's id for it — word cards refer to
/// its cue indices — and the cues themselves.
class LoadedCues extends Equatable {
  const LoadedCues({required this.sourceId, required this.cues});

  factory LoadedCues.fromJson(Map<String, dynamic> j) => LoadedCues(
    sourceId: j['source_id'] as int,
    cues: [
      for (final c in j['cues'] as List)
        Cue.fromJson(c as Map<String, dynamic>),
    ],
  );

  final int sourceId;
  final List<Cue> cues;

  @override
  List<Object?> get props => [sourceId, cues];
}

/// The subtitles the app reads, and the two ways it gets at them: the sidecar,
/// and the learner's own files.
abstract interface class SubtitleRepository {
  /// The `subtitle_sources` of a `POST /media/open` answer, already fetched by
  /// the player. Takes the response so the file is opened once, not once per
  /// feature. A payload of the wrong shape throws, as every entity's
  /// `fromJson` here does; there is no request to fail.
  List<SubtitleSource> sourcesFromOpenMedia(Map<String, dynamic> media);

  /// The cues of one source of the open file.
  Future<Result<LoadedCues>> loadCues({
    required String mediaId,
    required SubtitleSource source,
  });

  /// The cues of a subtitle file the learner picked, which the sidecar treats as
  /// an ordinary external source.
  Future<Result<LoadedCues>> loadExternalSubtitleFile({
    required String mediaId,
    required String absolutePath,
    required String codec,
    required String title,
  });

  /// Saves how far the file's subtitles run ahead of its audio, so the shift
  /// survives leaving the film.
  Future<Result<Unit>> saveOffset({
    required String mediaId,
    required Duration offset,
  });
}

/// The words the OS file dialog draws, in the interface language the caller is
/// already drawing in.
typedef SubtitleFileTypeLabels = ({String subtitles, String allFiles});

/// Opens the OS file dialog for a subtitle file.
abstract interface class SubtitleFilePicker {
  /// The picked file as a source, or null when the dialog was cancelled. A
  /// picked file always has a [SubtitleSource.codec] and a
  /// [SubtitleSource.title]: both come from its name.
  Future<SubtitleSource?> pick(SubtitleFileTypeLabels labels);
}
