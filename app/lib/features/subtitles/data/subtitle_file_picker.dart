import 'package:file_selector/file_selector.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';

/// The subtitle formats the file dialog offers.
const subtitleExtensions = ['srt', 'vtt', 'ass', 'ssa', 'sub'];

/// The source a picked file is, read off its name: the last dot-segment is the
/// codec, and the whole name is the title. A name with no dot gives itself as
/// its own codec — the sidecar is what decides whether it can read it.
SubtitleSource externalSourceFor(String path, String name) => SubtitleSource(
  kind: SubtitleSourceKind.external,
  locator: path,
  // A picked file is never tagged: its language is in its name or nowhere.
  lang: null,
  codec: name.split('.').last.toLowerCase(),
  title: name,
);

/// [SubtitleFilePicker] over the OS file dialog.
class SubtitleFilePickerImpl implements SubtitleFilePicker {
  const SubtitleFilePickerImpl();

  @override
  Future<SubtitleSource?> pick(SubtitleFileTypeLabels labels) async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: labels.subtitles, extensions: subtitleExtensions),
        XTypeGroup(label: labels.allFiles),
      ],
    );
    if (file == null) return null;
    return externalSourceFor(file.path, file.name);
  }
}
