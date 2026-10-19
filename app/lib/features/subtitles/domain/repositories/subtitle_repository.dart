import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_load_update.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// Reads subtitle sources and persists their offset.
abstract interface class SubtitleRepository {
  /// Streams the cues and loading progress for one source.
  Stream<Result<SubtitleLoadUpdate>> watchCues({
    required String mediaId,
    required SubtitleSource source,
  });

  /// Saves the subtitle offset for [mediaId].
  Future<Result<Unit>> saveOffset({
    required String mediaId,
    required Duration offset,
  });
}

/// Localized labels for the subtitle file picker.
typedef SubtitleFileTypeLabels = ({String subtitles, String allFiles});

/// Opens the OS file dialog for a subtitle file.
abstract interface class SubtitleFilePicker {
  /// Returns the picked source, or null when the dialog is cancelled.
  Future<SubtitleSource?> pick(SubtitleFileTypeLabels labels);
}
