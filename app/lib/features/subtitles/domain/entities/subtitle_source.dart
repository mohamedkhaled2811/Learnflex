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
  });

  factory SubtitleSource.fromJson(Map<String, dynamic> j) => SubtitleSource(
    kind: SubtitleSourceKind.fromWire(j['kind'] as String?),
    locator: j['locator'] as String,
    lang: j['lang'] as String?,
    codec: j['codec'] as String?,
    title: j['title'] as String?,
    // The wire calls a picture track 'image'; the entity calls it what it is.
    isImageBased: j['image'] == true,
  );

  final SubtitleSourceKind kind;

  /// What the sidecar loads the track by: a path for a file, a track id for
  /// one inside the film.
  final String locator;

  final String? lang, codec, title;

  /// A picture track (PGS, VobSub): the menu lists it and nothing can read its
  /// words, so it is never picked for the main line.
  final bool isImageBased;

  /// Two sources are the same track when the sidecar would load them the same
  /// way — same [kind], same [locator]. The labels are not part of it: the same
  /// file picked twice is one menu entry, not two.
  @override
  List<Object?> get props => [kind, locator];
}

/// SPEC › Subtitle pipeline order: an external file in the target language (or with
/// no language in its name, when [untaggedCounts]), then an embedded text track in it,
/// then subtitles made earlier by speech recognition.
SubtitleSource? defaultSource(
  List<SubtitleSource> sources,
  String target, {
  bool untaggedCounts = true,
}) {
  bool fits(SubtitleSource s, {required bool untaggedOk}) =>
      !s.isImageBased &&
      (Languages.normalize(s.lang) == target || (untaggedOk && s.lang == null));
  for (final s in sources) {
    if (s.kind == SubtitleSourceKind.external &&
        fits(s, untaggedOk: untaggedCounts)) {
      return s;
    }
  }
  for (final kind in [
    SubtitleSourceKind.embedded,
    SubtitleSourceKind.whisper,
  ]) {
    for (final s in sources) {
      if (s.kind == kind && fits(s, untaggedOk: false)) return s;
    }
  }
  return null;
}
