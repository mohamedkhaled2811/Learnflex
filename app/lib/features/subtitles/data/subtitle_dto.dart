import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_load_update.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

class SubtitleLoadUpdateDto {
  const SubtitleLoadUpdateDto({
    this.sourceId,
    this.cues = const [],
    this.isComplete = true,
    this.progress = 1,
    this.readThroughMs,
  });

  factory SubtitleLoadUpdateDto.fromJson(Map<String, dynamic> json) =>
      SubtitleLoadUpdateDto(
        sourceId: json['source_id'] as int?,
        cues: [
          for (final cue in json['cues'] as List)
            CueDto.fromJson(cue as Map<String, dynamic>).toDomain(),
        ],
        isComplete: json['ready'] as bool? ?? true,
        progress: (json['progress'] as num?)?.toDouble() ?? 1,
        readThroughMs: json['read_through_ms'] as int?,
      );

  final int? sourceId;
  final List<Cue> cues;
  final bool isComplete;
  final double progress;
  final int? readThroughMs;

  SubtitleLoadUpdate toDomain() => SubtitleLoadUpdate(
    sourceId: sourceId,
    cues: cues,
    isComplete: isComplete,
    progress: progress,
    readThrough: readThroughMs == null
        ? null
        : Duration(milliseconds: readThroughMs!),
  );
}

/// A subtitle cue from the sidecar.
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

/// A subtitle source from the sidecar.
class SubtitleSourceDto {
  const SubtitleSourceDto({
    required this.kind,
    required this.locator,
    this.lang,
    this.codec,
    this.title,
    this.image = false,
    this.isDefault = false,
    this.isForced = false,
    this.isHearingImpaired = false,
  });

  factory SubtitleSourceDto.fromJson(Map<String, dynamic> json) =>
      SubtitleSourceDto(
        kind: json['kind'] as String?,
        locator: json['locator'] as String,
        lang: json['lang'] as String?,
        codec: json['codec'] as String?,
        title: json['title'] as String?,
        image: json['image'] == true,
        isDefault: json['default'] == true,
        isForced: json['forced'] == true,
        isHearingImpaired: json['hearing_impaired'] == true,
      );

  /// The source kind, or null when the wire omits it.
  final String? kind;
  final String locator;
  final String? lang;
  final String? codec;
  final String? title;
  final bool image;
  final bool isDefault;
  final bool isForced;
  final bool isHearingImpaired;

  SubtitleSource toDomain() => SubtitleSource(
    kind: SubtitleSourceKind.fromWire(kind),
    locator: locator,
    lang: lang,
    codec: codec,
    title: title,
    isImageBased: image,
    isDefault: isDefault,
    isForced: isForced,
    isHearingImpaired: isHearingImpaired,
  );
}
