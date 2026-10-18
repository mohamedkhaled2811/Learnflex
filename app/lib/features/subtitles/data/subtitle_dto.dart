import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// The subtitles' wire shapes: `POST /subtitles/load`, and the tracks that
/// `POST /media/open` lists.
///
/// These answers arrive from two places — a load of its own, and the answer to
/// opening the file, which the player reads before it can ask for anything — and
/// both are read here rather than at each call site.
class LoadedCuesDto {
  const LoadedCuesDto({
    this.sourceId,
    this.cues = const [],
    this.ready = true,
    this.progress = 1,
  });

  factory LoadedCuesDto.fromJson(Map<String, dynamic> json) => LoadedCuesDto(
    // The sidecar's id for the source, which word cards refer to by cue index. A
    // track inside the film answers null until every line of it has been read.
    sourceId: json['source_id'] as int?,
    cues: [
      for (final cue in json['cues'] as List)
        CueDto.fromJson(cue as Map<String, dynamic>).toDomain(),
    ],
    // Only a track inside the film is read a part at a time; a file beside it
    // and a transcript answer whole.
    ready: json['ready'] as bool? ?? true,
    progress: (json['progress'] as num?)?.toDouble() ?? 1,
  );

  final int? sourceId;

  /// The lines, in start order. A source with no lines yet answers with none.
  final List<Cue> cues;

  /// Every line is read and stored.
  final bool ready;

  /// The share of the film read so far, from 0 to 1.
  final double progress;

  LoadedCues toDomain() =>
      LoadedCues(sourceId: sourceId, cues: cues, ready: ready, progress: progress);
}

/// One subtitle line as the sidecar returns it.
class CueDto {
  const CueDto({
    required this.index,
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  factory CueDto.fromJson(Map<String, dynamic> json) => CueDto(
    index: json['index'] as int,
    startMs: json['start_ms'] as int,
    endMs: json['end_ms'] as int,
    text: json['text'] as String,
  );

  final int index;
  final int startMs;
  final int endMs;
  final String text;

  Cue toDomain() => Cue(
    index,
    Duration(milliseconds: startMs),
    Duration(milliseconds: endMs),
    text,
  );
}

/// One subtitle track as the sidecar names it.
class SubtitleSourceDto {
  const SubtitleSourceDto({
    required this.kind,
    required this.locator,
    this.lang,
    this.codec,
    this.title,
    this.image = false,
  });

  factory SubtitleSourceDto.fromJson(
    Map<String, dynamic> json,
  ) => SubtitleSourceDto(
    kind: json['kind'] as String?,
    locator: json['locator'] as String,
    lang: json['lang'] as String?,
    codec: json['codec'] as String?,
    title: json['title'] as String?,
    // The wire calls a picture track 'image'; the entity calls it what it is.
    image: json['image'] == true,
  );

  /// The kind as the sidecar names it, or null for a file beside the film.
  final String? kind;
  final String locator;
  final String? lang;
  final String? codec;
  final String? title;
  final bool image;

  SubtitleSource toDomain() => SubtitleSource(
    kind: SubtitleSourceKind.fromWire(kind),
    locator: locator,
    lang: lang,
    codec: codec,
    title: title,
    isImageBased: image,
  );
}
