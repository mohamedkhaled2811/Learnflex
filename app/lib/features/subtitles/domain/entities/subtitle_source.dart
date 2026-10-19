import 'package:equatable/equatable.dart';
import 'package:learnflex/core/strings/languages_manager.dart';

/// The three kinds of subtitle the sidecar can offer (SPEC › Subtitle pipeline):
/// a file beside the film, a track inside it, and one made from its audio.
enum SubtitleSourceKind {
  external,
  embedded,
  whisper;

  /// The kind the sidecar names on the wire. A name it does not use is read as
  /// [external] — a file beside the film.
  // ponytail: widen when the sidecar grows a fourth kind.
  static SubtitleSourceKind fromWire(String? value) => switch (value) {
    'embedded' => SubtitleSourceKind.embedded,
    'whisper' => SubtitleSourceKind.whisper,
    _ => SubtitleSourceKind.external,
  };

  /// What the sidecar is sent back for this kind.
  String get wire => name;
}

/// One subtitle track: where it is, what language it is in, and how it reads.
class SubtitleSource extends Equatable {
  const SubtitleSource({
    required this.kind,
    required this.locator,
    this.lang,
    this.codec,
    this.title,
    this.isImageBased = false,
    this.isDefault = false,
    this.isForced = false,
    this.isHearingImpaired = false,
  });

  final SubtitleSourceKind kind;

  /// What the sidecar loads the track by: a path for a file, a track id for
  /// one inside the film.
  final String locator;

  final String? lang, codec, title;

  /// A picture track (PGS, VobSub): the menu lists it and nothing can read its
  /// words, so it is never picked for the main line.
  final bool isImageBased;

  final bool isDefault;
  final bool isForced;
  final bool isHearingImpaired;

  /// Two sources are the same track when the sidecar would load them the same
  /// way — same [kind], same [locator]. The labels are not part of it: the same
  /// file picked twice is one menu entry, not two.
  @override
  List<Object?> get props => [kind, locator];
}

/// Selects a readable source in [target], optionally allowing an untagged file.
SubtitleSource? defaultSource(
  List<SubtitleSource> sources,
  String target, {
  bool untaggedCounts = true,
  String? audioLanguage,
}) {
  final candidates = [
    for (final source in sources)
      if (!source.isImageBased &&
          (Languages.normalize(source.lang) == target ||
              (untaggedCounts &&
                  source.kind == SubtitleSourceKind.external &&
                  source.lang == null)))
        source,
  ];
  return _bestSubtitleSource(candidates, audioLanguage: audioLanguage);
}

/// Picks the most suitable readable source when no preferred language exists.
SubtitleSource? bestAvailableSource(
  List<SubtitleSource> sources, {
  String? audioLanguage,
}) => _bestSubtitleSource(
  sources.where((source) => !source.isImageBased).toList(),
  audioLanguage: audioLanguage,
);

SubtitleSource? _bestSubtitleSource(
  List<SubtitleSource> candidates, {
  String? audioLanguage,
}) {
  if (candidates.isEmpty) return null;
  final ranked = candidates.indexed.toList()
    ..sort((a, b) {
      final leftRank = _subtitleRank(a.$2, audioLanguage);
      final rightRank = _subtitleRank(b.$2, audioLanguage);
      for (var i = 0; i < leftRank.length; i++) {
        final compared = leftRank[i].compareTo(rightRank[i]);
        if (compared != 0) return compared;
      }
      return a.$1.compareTo(b.$1);
    });
  return ranked.first.$2;
}

List<int> _subtitleRank(SubtitleSource source, String? audioLanguage) {
  final title = source.title?.toLowerCase() ?? '';
  final commentary = RegExp(r'\b(commentary|comment)\b').hasMatch(title);
  final forced = source.isForced || RegExp(r'\bforced\b').hasMatch(title);
  final hearingImpaired =
      source.isHearingImpaired ||
      RegExp(r'\b(sdh|closed captions?|hearing impaired)\b').hasMatch(title);
  final kindRank = switch (source.kind) {
    SubtitleSourceKind.external => 0,
    SubtitleSourceKind.embedded => 1,
    SubtitleSourceKind.whisper => 2,
  };
  return [
    commentary ? 1 : 0,
    forced ? 1 : 0,
    hearingImpaired ? 1 : 0,
    _localeRank(source.lang, audioLanguage),
    kindRank,
    source.isDefault ? 0 : 1,
  ];
}

int _localeRank(String? sourceLanguage, String? audioLanguage) {
  if (sourceLanguage == null || audioLanguage == null) return 0;
  if (Languages.normalize(sourceLanguage) !=
      Languages.normalize(audioLanguage)) {
    return 0;
  }
  final sourceParts = sourceLanguage
      .toLowerCase()
      .replaceAll('_', '-')
      .split('-');
  final audioParts = audioLanguage
      .toLowerCase()
      .replaceAll('_', '-')
      .split('-');
  if (audioParts.length < 2) return 0;
  if (sourceParts.length < 2) return 1;
  return sourceParts.skip(1).join('-') == audioParts.skip(1).join('-') ? 0 : 2;
}
