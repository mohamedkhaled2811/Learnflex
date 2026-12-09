import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';
import 'package:learnflex/features/word_cards/presentation/cubit/deck_state.dart';

/// One subtitle source's pre-watch analysis: starts the deck, listens to it
/// while it finds cards, and answers for the learner.
///
/// One of these belongs to one source. Choosing another one throws the last away
/// and starts again, which is why [close] cancels the job rather than only
/// stopping the listening.
class DeckCubit extends AppCubit<DeckState> {
  DeckCubit(this._deck, {required this.sourceId}) : super(const DeckState());

  final DeckRepository _deck;

  /// The subtitle source this deck is the analysis of.
  final int sourceId;

  StreamSubscription<Result<DeckEvent>>? _events;

  /// Starts the deck, or picks an earlier run back up. A deck that is finished
  /// is only loaded: there is nothing left to run.
  Future<void> start() async {
    emit(state.copyWith(status: DeckStatus.starting, error: null));
    final started = await _deck.start(sourceId);
    if (isClosed) return;
    switch (started) {
      case Right(value: final deck):
        emit(state.copyWith(deckId: deck.deckId));
        // Listen before reading, so no batch saved in between is missed.
        if (deck.isPreparing) _listen();
        await _snapshot();
      case Left(value: final failure):
        _fail(failure.message);
    }
  }

  /// The quiz is over, finished or skipped: stop finding cards and translate the
  /// ones marked unknown. Unanswered cards stay untranslated.
  Future<void> translate() async {
    final id = state.deckId;
    if (id == null || isClosed) return;
    await _events?.cancel();
    _events = null;
    if (isClosed) return;
    emit(state.copyWith(status: DeckStatus.translating));
    final translated = await _deck.translate(id);
    if (isClosed) return;
    switch (translated) {
      case Right():
        _listen();
        await _snapshot();
      case Left(value: final failure):
        _fail(failure.message);
    }
  }

  /// What the learner said about one word. It stands at once; a save that fails
  /// is logged and nothing else changes.
  Future<void> answer(String lemma, WordStatus status) async {
    emit(state.copyWith(answers: {...state.answers, lemma: status}));
    final saved = await _deck.answer(lemma, status);
    if (saved case Left(value: final failure)) {
      debugPrint('word status not saved: ${failure.message}');
    }
  }

  /// The file was closed or another source picked: stop listening and stop the
  /// job. What is saved stays, and the next [start] resumes it.
  @override
  Future<void> close() {
    _events?.cancel();
    _events = null;
    final id = state.deckId;
    if (id != null && !state.finished) unawaited(_deck.cancel(id));
    return super.close();
  }

  void _listen() {
    final id = state.deckId;
    if (id == null) return;
    _events?.cancel();
    _events = _deck.events(id).listen(_onEvent, onError: _onStreamError);
  }

  void _onStreamError(Object error) => _fail('$error');

  void _onEvent(Result<DeckEvent> event) {
    if (isClosed) return;
    switch (event) {
      case Left(value: final failure):
        _fail(failure.message);
      case Right(value: final value):
        switch (value) {
          case DeckProgress(progress: final progress):
            emit(state.copyWith(progress: progress));
          case DeckCardsSaved(cards: final more):
            final folded = _fold(state.cards, state.answers, more);
            emit(state.copyWith(cards: folded.cards, answers: folded.answers));
            // The counts exist once the words step is saved.
            if (state.comprehension == null) unawaited(_refresh());
          case DeckStatusChanged(error: final error):
            emit(state.copyWith(error: error));
            // The deck's status comes with the re-read, which also catches
            // anything saved while the stream was connecting.
            unawaited(_refresh());
        }
    }
  }

  /// Reads everything the deck knows. A failure here stops the deck: the screen
  /// has to say why.
  Future<void> _snapshot() async {
    final id = state.deckId;
    if (id == null) return;
    final read = await _deck.snapshot(id);
    if (isClosed) return;
    switch (read) {
      case Left(value: final failure):
        _fail(failure.message);
      case Right(value: final snapshot):
        _apply(snapshot);
    }
  }

  /// Re-reads after an event, on a best-effort basis: the deck is already
  /// saying what it is doing through the stream, so a re-read that fails leaves
  /// the list a moment behind rather than stopping anything.
  Future<void> _refresh() async {
    final id = state.deckId;
    if (id == null) return;
    final read = await _deck.snapshot(id);
    if (isClosed) return;
    switch (read) {
      case Left():
        return;
      case Right(value: final snapshot):
        _apply(snapshot);
    }
  }

  void _apply(DeckSnapshot snapshot) {
    final folded = _fold(state.cards, state.answers, snapshot.cards);
    emit(
      state.copyWith(
        status: snapshot.status,
        progress: snapshot.progress,
        cards: folded.cards,
        answers: folded.answers,
        // Null until the words step is saved; before that there is nothing to
        // estimate comprehension from, so what is held stands.
        comprehension: snapshot.comprehension ?? state.comprehension,
      ),
    );
  }

  void _fail(String message) {
    if (isClosed) return;
    emit(state.copyWith(status: DeckStatus.failed, error: message));
  }
}

/// Folds [more] into what the deck already holds.
///
/// A card that was there untranslated is replaced by its translated copy, a card
/// that is new brings the answer the sidecar has for it, and the two end in the
/// order the deck numbers them. An answer already given is not overwritten by a
/// card that still carries the old one.
({List<WordCard> cards, Map<String, WordStatus> answers}) _fold(
  List<WordCard> cards,
  Map<String, WordStatus> answers,
  List<WordCard> more,
) {
  final merged = [...cards];
  final mergedAnswers = {...answers};
  for (final card in more) {
    final i = merged.indexWhere((old) => old.id == card.id);
    if (i >= 0) {
      if (card.translated) merged[i] = card;
      continue;
    }
    merged.add(card);
    if (card.status case final WordStatus status) {
      mergedAnswers[card.lemma] = status;
    }
  }
  // Every card in a deck names the line it was found in, so the key is there;
  // the fallback is what keeps a card without one from sorting ahead of all of
  // them rather than ending the sort.
  merged.sort((a, b) => (a.firstCueIndex ?? 0).compareTo(b.firstCueIndex ?? 0));
  return (cards: merged, answers: mergedAnswers);
}
