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
    this.mediaId,
    this.mediaTitle,
    this.mediaPath,
    required this.fileExists,
    this.start,
    this.end,
    this.offset = Duration.zero,
    this.dueAt,
    required this.savedAt,
  });

  /// How far before the line's start a clip opens.
  static const clipLead = Duration(seconds: 2);

  /// How far past the line's end a clip stops.
  static const clipTail = Duration(seconds: 1);

  final int id;
  final String term, lemma, kind, translation, explanation, sentence;
  final String? ipa, notes, mediaId, mediaTitle, mediaPath;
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
    mediaId: mediaId,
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
    mediaId,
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
