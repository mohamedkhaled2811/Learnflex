import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';

/// One word card as the sidecar sends it, and as `POST /vocabulary` wants it back.
///
/// The card is the only thing in the app that goes out as well as in: saving a
/// card hands the sidecar the very shape it answered with. That round trip is
/// why this is a mapper in both directions rather than a reader — [toDomain] for
/// the app, [fromDomain] for the wire — and why [toJson] writes back everything
/// [fromJson] read.
///
/// The card is also as complete here as the entity it builds: the sidecar may
/// leave out a lemma or a type, and [fromJson] fills them in, so nothing
/// downstream has to ask what a missing key means.
class WordCardDto {
  const WordCardDto({
    required this.term,
    required this.lemma,
    required this.type,
    this.id,
    this.firstCueIdx,
    this.ipa,
    this.register,
    this.difficulty,
    this.translation,
    this.meaningInContext,
    this.explanation,
    this.example,
    this.saved = false,
    this.translated = true,
    this.status,
    this.occurrences = const [],
  });

  factory WordCardDto.fromJson(Map<String, dynamic> json) => WordCardDto(
    // A deck card has an integer id; a card made on demand answers with the
    // request id the model was given, which is a string and means nothing here.
    id: switch (json['id']) {
      final int id => id,
      _ => null,
    },
    firstCueIdx: json['first_cue_idx'] as int?,
    term: json['term'] as String,
    lemma: json['lemma'] as String? ?? json['term'] as String,
    type: json['type'] as String? ?? 'word',
    ipa: json['ipa'] as String?,
    register: json['register'] as String?,
    difficulty: json['difficulty'] as String?,
    translation: json['translation'] as String?,
    meaningInContext: json['meaning_in_context'] as String?,
    explanation: json['explanation'] as String?,
    example: json['example'] as String?,
    saved: json['saved'] == true,
    // Only a deck card says whether it has been translated; a card made on
    // demand is translated by definition, since asking for it is what made it.
    translated: json['translated'] != false,
    status: json['status'] as String?,
    occurrences: [
      for (final occurrence in json['occurrences'] as List? ?? const [])
        WordCardOccurrenceDto.fromJson(occurrence as Map<String, dynamic>),
    ],
  );

  factory WordCardDto.fromDomain(WordCard card) => WordCardDto(
    id: card.id,
    firstCueIdx: card.firstCueIndex,
    term: card.term,
    lemma: card.lemma,
    type: card.type,
    ipa: card.ipa,
    register: card.register,
    difficulty: card.difficulty,
    translation: card.translation,
    meaningInContext: card.meaningInContext,
    explanation: card.explanation,
    example: card.example,
    saved: card.saved,
    translated: card.translated,
    status: card.status?.wire,
    occurrences: [
      for (final occurrence in card.occurrences)
        WordCardOccurrenceDto.fromDomain(occurrence),
    ],
  );

  final int? id;
  final int? firstCueIdx;
  final String term;
  final String lemma;
  final String type;
  final String? ipa;
  final String? register;
  final String? difficulty;
  final String? translation;
  final String? meaningInContext;
  final String? explanation;
  final String? example;
  final bool saved;
  final bool translated;
  final String? status;
  final List<WordCardOccurrenceDto> occurrences;

  /// The card as the sidecar sends it, so it can be handed back on.
  Map<String, dynamic> toJson() => {
    'id': id,
    'first_cue_idx': firstCueIdx,
    'term': term,
    'lemma': lemma,
    'type': type,
    'ipa': ipa,
    'register': register,
    'difficulty': difficulty,
    'translation': translation,
    'meaning_in_context': meaningInContext,
    'explanation': explanation,
    'example': example,
    'saved': saved,
    'translated': translated,
    'status': status,
    'occurrences': [for (final o in occurrences) o.toJson()],
  };

  WordCard toDomain() => WordCard(
    id: id,
    firstCueIndex: firstCueIdx,
    term: term,
    lemma: lemma,
    type: type,
    ipa: ipa,
    register: register,
    difficulty: difficulty,
    translation: translation,
    meaningInContext: meaningInContext,
    explanation: explanation,
    example: example,
    saved: saved,
    translated: translated,
    status: switch (status) {
      final String status => WordStatus.fromWire(status),
      _ => null,
    },
    occurrences: [for (final o in occurrences) o.toDomain()],
  );
}

/// One line a term is heard in: which cue, and when in it.
class WordCardOccurrenceDto {
  const WordCardOccurrenceDto({required this.cueIdx, required this.startMs});

  factory WordCardOccurrenceDto.fromJson(Map<String, dynamic> json) =>
      WordCardOccurrenceDto(
        cueIdx: json['cue_idx'] as int,
        startMs: json['start_ms'] as int,
      );

  factory WordCardOccurrenceDto.fromDomain(WordCardOccurrence occurrence) =>
      WordCardOccurrenceDto(
        cueIdx: occurrence.cueIndex,
        startMs: occurrence.start.inMilliseconds,
      );

  final int cueIdx;

  /// Where in the line it starts, in milliseconds — the wire's unit. The
  /// entity holds a [Duration], because that is what a player is asked for.
  final int startMs;

  Map<String, dynamic> toJson() => {'cue_idx': cueIdx, 'start_ms': startMs};

  WordCardOccurrence toDomain() =>
      WordCardOccurrence(cueIdx, Duration(milliseconds: startMs));
}
