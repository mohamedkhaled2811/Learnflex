import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// The two lines a film opens with.
typedef DefaultLines = ({SubtitleSource? main, SubtitleSource? native});

/// Which two subtitle sources a film opens with: the learner's target language
/// first, then their own from whatever the first one did not take, where an
/// untagged file does not count for the second.
///
/// The rule is [defaultSource] over a list that the first pick has already had
/// its way with. It needs no state and no sidecar, so it is asked here and the
/// cubit keeps only the answer.
class PickDefaultSource {
  const PickDefaultSource();

  DefaultLines call(
    List<SubtitleSource> sources, {
    required String targetLang,
    required String nativeLang,
  }) {
    final main = defaultSource(sources, targetLang);
    return (
      main: main,
      native: defaultSource(
        sources.where((s) => s != main).toList(),
        nativeLang,
        untaggedCounts: false,
      ),
    );
  }
}
