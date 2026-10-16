import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';

/// One word card: the term as it is used, its translation and the sentences
/// around it. A card comes either from a deck — the pre-watch analysis found
/// the word and asks about it — or from the single-card call made when the
/// learner clicks a word, which is why [id] and [occurrences] can be empty.
class WordCard extends Equatable {
  const WordCard({
    required this.term,
    required this.lemma,
    required this.type,
    this.id,
    this.firstCueIndex,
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

  factory WordCard.fromJson(Map<String, dynamic> j) => WordCard(
    // A deck card has an integer id; a card made on demand answers with the
    // request id the model was given, which is a string and means nothing here.
    id: switch (j['id']) {
      final int id => id,
      _ => null,
    },
    firstCueIndex: j['first_cue_idx'] as int?,
    term: j['term'] as String,
    lemma: j['lemma'] as String? ?? j['term'] as String,
    type: j['type'] as String? ?? 'word',
    ipa: j['ipa'] as String?,
    register: j['register'] as String?,
    difficulty: j['difficulty'] as String?,
    translation: j['translation'] as String?,
    meaningInContext: j['meaning_in_context'] as String?,
    explanation: j['explanation'] as String?,
    example: j['example'] as String?,
    saved: j['saved'] == true,
    // Only a deck card says whether it has been translated; a card made on
    // demand is translated by definition, since asking for it is what made it.
    translated: j['translated'] != false,
    status: j['status'] as String?,
    occurrences: [
      for (final o in j['occurrences'] as List? ?? const [])
        WordCardOccurrence.fromJson(o as Map<String, dynamic>),
    ],
  );

  /// The card as the sidecar sends it, so it can be handed back on. Everything
  /// [fromJson] reads is written, which is what makes the round trip close.
  Map<String, dynamic> toJson() => {
    'id': id,
    'first_cue_idx': firstCueIndex,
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

  /// The deck's own id for the card, or null for one made on demand.
  final int? id;

  /// The line the card belongs to, as the deck numbers it. Null for a card made
  /// on demand, which belongs to the line it was clicked in and to no other.
  final int? firstCueIndex;

  final String term;
  final String lemma;

  /// What kind of term it is: a plain word, a phrasal verb, an idiom, slang.
  final String type;

  final String? ipa;
  final String? register;
  final String? difficulty;
  final String? translation;
  final String? meaningInContext;
  final String? explanation;
  final String? example;

  /// Whether the word is already in the learner's vocabulary, as the sidecar
  /// last answered.
  final bool saved;

  /// Whether the deck has translated this card yet.
  final bool translated;

  /// The learner's word status: known, learning or unknown, when it has one.
  final String? status;

  /// The lines the term is heard in, for a deck card.
  final List<WordCardOccurrence> occurrences;

  /// The tags the card is drawn with. A plain word and a neutral register say
  /// nothing, so neither is one.
  List<String> get tags => [
    type,
    ?register,
    ?difficulty,
  ].where((tag) => tag != 'neutral' && tag != 'word').toList();

  /// Whether the term is more than one word, which the timeline marks and the
  /// card's border draw differently.
  bool get expression => type != 'word';

  /// Whether the term is heard in line [cueIndex].
  bool occursIn(int cueIndex) =>
      occurrences.any((occurrence) => occurrence.cueIndex == cueIndex);

  WordCard copyWith({
    Object? translation = unset,
    Object? saved = unset,
    Object? status = unset,
  }) => WordCard(
    term: term,
    lemma: lemma,
    type: type,
    id: id,
    firstCueIndex: firstCueIndex,
    ipa: ipa,
    register: register,
    difficulty: difficulty,
    translation: identical(translation, unset)
        ? this.translation
        : translation as String?,
    meaningInContext: meaningInContext,
    explanation: explanation,
    example: example,
    saved: identical(saved, unset) ? this.saved : saved as bool,
    translated: translated,
    status: identical(status, unset) ? this.status : status as String?,
    occurrences: occurrences,
  );

  @override
  List<Object?> get props => [
    id,
    firstCueIndex,
    term,
    lemma,
    type,
    ipa,
    register,
    difficulty,
    translation,
    meaningInContext,
    explanation,
    example,
    saved,
    translated,
    status,
    occurrences,
  ];
}

/// One line a term is heard in: which cue, and when in it.
class WordCardOccurrence extends Equatable {
  const WordCardOccurrence(this.cueIndex, this.start);

  factory WordCardOccurrence.fromJson(Map<String, dynamic> j) =>
      WordCardOccurrence(
        j['cue_idx'] as int,
        Duration(milliseconds: j['start_ms'] as int),
      );

  final int cueIndex;
  final Duration start;

  Map<String, dynamic> toJson() => {
    'cue_idx': cueIndex,
    'start_ms': start.inMilliseconds,
  };

  @override
  List<Object?> get props => [cueIndex, start];
}

/// One term as used in one line of one source: what a card made on demand is
/// cached under, and what "already saved" is remembered for. The term is held
/// as it was written, and compared without case, so one word clicked twice in
/// the same line is one card.
class WordCardKey extends Equatable {
  const WordCardKey({
    required this.sourceId,
    required this.cueIndex,
    required this.term,
  });

  final int sourceId;
  final int cueIndex;
  final String term;

  @override
  List<Object?> get props => [sourceId, cueIndex, term.toLowerCase()];
}
