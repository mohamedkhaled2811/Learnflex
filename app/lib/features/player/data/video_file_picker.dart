import 'package:file_selector/file_selector.dart';
import 'package:learnflex/features/player/domain/repositories/video_file_picker.dart';

/// The video formats the file dialog offers (SPEC › Video playback).
///
/// The list is a convenience, not a filter: anything else opens under the
/// dialog's "All files" group, so a container this list has never heard of is
/// still the learner's to pick and the engine's to try.
const videoExtensions = [
  'mkv',
  'mp4',
  'm4v',
  'mov',
  'avi',
  'webm',
  'ts',
  'm2ts',
  'mts',
  'flv',
  'wmv',
  'asf',
  'mpg',
  'mpeg',
  'vob',
  'ogv',
  '3gp',
];

/// [VideoFilePicker] over the OS file dialog.
class VideoFilePickerImpl implements VideoFilePicker {
  const VideoFilePickerImpl();

  @override
  Future<String?> pick(VideoFileTypeLabels labels) async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: labels.videoFiles, extensions: videoExtensions),
        XTypeGroup(label: labels.allFiles),
      ],
    );
    return file?.path;
  }
}
