import 'package:learnflex/features/vocabulary/domain/entities/film.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// The saved words' wire shapes: a page of the list, an entry on its own, the
/// films the learner has words from, and what an export wrote.
///
/// Times arrive in two units here and neither is what the app works in:
/// milliseconds for a line, seconds for a day. Both conversions are here, which
/// is why an entry's clip maths can be about Durations without asking where the
/// wire stopped being involved.
class VocabEntryDto {
  const VocabEntryDto({
    required this.id,
    required this.term,
    required this.lemma,
    required this.kind,
    required this.translation,
    required this.explanation,
    required this.sentence,
    required this.status,
    required this.fileExists,
    required this.savedAtSeconds,
    this.ipa,
    this.notes,
    this.mediaId,
    this.mediaTitle,
    this.mediaPath,
    this.startMs,
    this.endMs,
    this.offsetMs = 0,
    this.dueAt,
  });

  factory VocabEntryDto.fromJson(Map<String, dynamic> json) => VocabEntryDto(
    id: json['id'] as int,
    term: json['term'] as String,
    lemma: json['lemma'] as String,
    kind: json['kind'] as String,
    translation: json['translation'] as String,
    explanation: json['explanation'] as String,
    ipa: json['ipa'] as String?,
    sentence: json['sentence'] as String,
    notes: json['notes'] as String?,
    status: json['status'] as String,
    mediaId: json['media_id'] as String?,
    mediaTitle: json['media_title'] as String?,
    mediaPath: json['media_path'] as String?,
    // False once the film has been moved or deleted, which is why it is asked
    // for rather than worked out from the path.
    fileExists: json['file_exists'] as bool,
    startMs: json['start_ms'] as int?,
    endMs: json['end_ms'] as int?,
    // The film's subtitle sync offset; zero is a common enough value to be
    // absent on the wire rather than sent as 0.
    offsetMs: json['offset_ms'] as int? ?? 0,
    dueAt: json['due_at'] as int?,
    savedAtSeconds: json['created_at'] as int,
  );

  final int id;
  final String term;
  final String lemma;

  /// word, phrasal_verb, idiom, slang, expression — see `vocabKinds`.
  final String kind;
  final String translation;
  final String explanation;
  final String? ipa;

  /// The line the word is heard in, which is what the clip is cut from.
  final String sentence;

  final String? notes;

  /// unknown, learning or known.
  final String status;
  final String? mediaId;
  final String? mediaTitle;
  final String? mediaPath;
  final bool fileExists;
  final int? startMs;
  final int? endMs;
  final int offsetMs;
  final int? dueAt;

  /// When it was saved, in whole seconds. [VocabEntry.savedAt] is a [DateTime],
  /// and [VocabEntry.dueAt] stays the raw second count the review screen
  /// compares against.
  final int savedAtSeconds;

  VocabEntry toDomain() => VocabEntry(
    id: id,
    term: term,
    lemma: lemma,
    kind: kind,
    translation: translation,
    explanation: explanation,
    ipa: ipa,
    sentence: sentence,
    notes: notes,
    status: status,
    mediaId: mediaId,
    mediaTitle: mediaTitle,
    mediaPath: mediaPath,
    fileExists: fileExists,
    start: _ms(startMs),
    end: _ms(endMs),
    offset: _ms(offsetMs) ?? Duration.zero,
    dueAt: dueAt,
    savedAt: DateTime.fromMillisecondsSinceEpoch(savedAtSeconds * 1000),
  );

  static Duration? _ms(int? milliseconds) =>
      milliseconds == null ? null : Duration(milliseconds: milliseconds);
}

/// `GET /vocabulary`: one page of the list, and how many entries the filter
/// matches in all — which is not the length of the page, and is what the pager
/// and the "showing 50 of 312" line are drawn from.
class VocabularyPageDto {
  const VocabularyPageDto({required this.total, this.entries = const []});

  factory VocabularyPageDto.fromJson(Map<String, dynamic> json) =>
      VocabularyPageDto(
        entries: [
          for (final entry in json['entries'] as List)
            VocabEntryDto.fromJson(entry as Map<String, dynamic>).toDomain(),
        ],
        total: json['total'] as int,
      );

  final List<VocabEntry> entries;
  final int total;
}

/// `GET /vocabulary/films`: the films to filter the list by.
///
/// [Film] is already the five values the sidecar sends, so there is no
/// separate wire type here — the record is the shape.
class VocabularyFilmsDto {
  const VocabularyFilmsDto({this.films = const []});

  factory VocabularyFilmsDto.fromJson(Map<String, dynamic> json) =>
      VocabularyFilmsDto(
        films: [
          for (final film in json['films'] as List)
            (
              mediaId: (film as Map<String, dynamic>)['media_id'] as String,
              title: film['title'] as String,
              count: film['count'] as int,
              learning: film['learning'] as int,
              due: film['due'] as int,
            ),
        ],
      );

  final List<Film> films;
}

/// `POST /vocabulary/export`: how many words went into the file or the folder.
class ExportResultDto {
  const ExportResultDto({required this.written});

  factory ExportResultDto.fromJson(Map<String, dynamic> json) =>
      ExportResultDto(written: json['written'] as int);

  final int written;
}
