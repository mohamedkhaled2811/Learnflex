/// The words the OS file dialog draws, in the interface language the caller is
/// already drawing in.
typedef VideoFileTypeLabels = ({String videoFiles, String allFiles});

/// Opens the OS file dialog for a video (SPEC › Video playback).
abstract interface class VideoFilePicker {
  /// The picked file's path, or null when the dialog was cancelled.
  Future<String?> pick(VideoFileTypeLabels labels);
}
