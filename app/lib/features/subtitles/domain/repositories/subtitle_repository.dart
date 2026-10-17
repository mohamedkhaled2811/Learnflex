import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// The subtitles the app reads, and the two ways it gets at them: the sidecar,
/// and the learner's own files.
abstract interface class SubtitleRepository {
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
