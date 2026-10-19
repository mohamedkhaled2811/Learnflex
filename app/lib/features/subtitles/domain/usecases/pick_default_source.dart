import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// The two lines a film opens with.
typedef DefaultLines = ({SubtitleSource? main, SubtitleSource? native});

/// Picks readable subtitles in the learner's target language, then their own,
/// then any remaining language. A second line is only shown when the main line
/// is in the target language and a separate source exists in the native one.
class PickDefaultSource {
  const PickDefaultSource();

  DefaultLines call(
    List<SubtitleSource> sources, {
    required String targetLang,
    required String nativeLang,
    String? audioLanguage,
  }) {
    final target = Languages.normalize(targetLang) ?? targetLang;
    final native = Languages.normalize(nativeLang) ?? nativeLang;
    final main =
        defaultSource(
          sources,
          target,
          untaggedCounts: false,
          audioLanguage: audioLanguage,
        ) ??
        defaultSource(
          sources,
          native,
          untaggedCounts: false,
          audioLanguage: audioLanguage,
        ) ??
        bestAvailableSource(sources, audioLanguage: audioLanguage);
    final nativeSource =
        main != null &&
            target != native &&
            Languages.normalize(main.lang) == target
        ? defaultSource(
            sources.where((source) => source != main).toList(),
            native,
            untaggedCounts: false,
            audioLanguage: audioLanguage,
          )
        : null;
    return (main: main, native: nativeSource);
  }
}
