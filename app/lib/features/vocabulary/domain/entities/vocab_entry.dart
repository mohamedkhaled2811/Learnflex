import 'package:equatable/equatable.dart';

/// The kinds of term a saved card can hold.
const vocabKinds = ['word', 'phrasal_verb', 'idiom', 'slang', 'expression'];

/// A saved word, as the vocabulary list shows it.
class VocabEntry extends Equatable {
  const VocabEntry({
    required this.id,
    required this.term,
    required this.lemma,
    required this.kind,
    required this.translation,
    required this.explanation,
    this.ipa,
    required this.sentence,
    this.notes,
    required this.status,
    this.mediaTitle,
    this.mediaPath,
    required this.fileExists,
    this.start,
    this.end,
    this.offset = Duration.zero,
    this.dueAt,
    required this.savedAt,
  });

  factory VocabEntry.fromJson(Map<String, dynamic> j) => VocabEntry(
    id: j['id'] as int,
    term: j['term'] as String,
    lemma: j['lemma'] as String,
    kind: j['kind'] as String,
    translation: j['translation'] as String,
    explanation: j['explanation'] as String,
    ipa: j['ipa'] as String?,
    sentence: j['sentence'] as String,
    notes: j['notes'] as String?,
    status: j['status'] as String,
    mediaTitle: j['media_title'] as String?,
    mediaPath: j['media_path'] as String?,
    fileExists: j['file_exists'] as bool,
    start: _ms(j['start_ms']),
    end: _ms(j['end_ms']),
    offset: _ms(j['offset_ms']) ?? Duration.zero,
    dueAt: j['due_at'] as int?,
    savedAt: DateTime.fromMillisecondsSinceEpoch(
      (j['created_at'] as int) * 1000,
    ),
  );

  static Duration? _ms(Object? v) =>
      v == null ? null : Duration(milliseconds: v as int);

  /// How far before the line's start a clip opens.
  static const clipLead = Duration(seconds: 2);

  /// How far past the line's end a clip stops.
  static const clipTail = Duration(seconds: 1);

  final int id;
  final String term, lemma, kind, translation, explanation, sentence;
  final String? ipa, notes, mediaTitle, mediaPath;
  final bool fileExists;
  final Duration? start, end;

  /// The film's subtitle sync offset.
  final Duration offset;

  final int? dueAt;
  final DateTime savedAt;

  /// unknown | learning | known
  final String status;

  /// Whether the entry's clip can play: it has a line, and its file is still
  /// there.
  bool get canPlay =>
      fileExists && mediaPath != null && start != null && end != null;

  /// Player time the clip opens at, never before the start of the film.
  Duration get clipFrom {
    final d = start! + offset - clipLead;
    return d.isNegative ? Duration.zero : d;
  }

  /// Player time the clip stops at.
  Duration get clipTo => end! + offset + clipTail;

  VocabEntry copyWith({String? status, String? notes}) => VocabEntry(
    id: id,
    term: term,
    lemma: lemma,
    kind: kind,
    translation: translation,
    explanation: explanation,
    ipa: ipa,
    sentence: sentence,
    notes: notes ?? this.notes,
    status: status ?? this.status,
    mediaTitle: mediaTitle,
    mediaPath: mediaPath,
    fileExists: fileExists,
    start: start,
    end: end,
    offset: offset,
    dueAt: dueAt,
    savedAt: savedAt,
  );

  @override
  List<Object?> get props => [
    id,
    term,
    lemma,
    kind,
    translation,
    explanation,
    ipa,
    sentence,
    notes,
    status,
    mediaTitle,
    mediaPath,
    fileExists,
    start,
    end,
    offset,
    dueAt,
    savedAt,
  ];
}
