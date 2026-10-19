import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/entities/chat_message.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_state.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/domain/repositories/word_card_repository.dart';

/// The panel's one chronological stream of word cards and conversation, and
/// what the learner is asking of it.
///
/// A card can take seconds to arrive, so an entry is posted first and its card
/// written into it afterwards. The feed is append-only, which is what lets an
/// entry be addressed by its place in the list while the request is in flight.
/// The answers come from `ChatCubit` and are copied in by the panel, the one
/// place the two are put together; nothing here reads another cubit.
class FeedCubit extends Cubit<FeedState> {
  FeedCubit(this._cards) : super(const FeedState());

  final WordCardRepository _cards;

  /// The deck's card ids already in the feed as full cards, and the occurrences
  /// already posted. Kept beside the state rather than in it: neither is drawn,
  /// and both are thrown away with the file.
  final Set<int> _postedCards = {};
  final Set<String> _postedOccurrences = {};

  /// Moved when the file changes, so a card that arrives for the last one is
  /// dropped instead of being written into an entry of the new one that happens
  /// to be in the same place. The same reason [SubtitlesCubit] numbers its
  /// loads.
  int _generation = 0;

  /// Another file: everything goes, and the cards made for the last one with it.
  void clear() {
    ++_generation;
    _postedCards.clear();
    _postedOccurrences.clear();
    forgetCards();
    emit(const FeedState());
  }

  /// Another learner: the cards made for the last one are written for that
  /// learner's languages and level, so they go even when the feed stays.
  void forgetCards() => _cards.forgetAll();

  // --- the panel

  void togglePanel() => emit(state.copyWith(panelOpen: !state.panelOpen));

  void selectTab(FeedTab tab) => emit(state.copyWith(tab: tab));

  /// Opens the panel and puts the caret in the ask box, leaving what the next
  /// question is about as it is.
  void focusAskBox() => emit(
    state.copyWith(panelOpen: true, focusRequest: state.focusRequest + 1),
  );

  /// Sets what the next question is about and puts the caret in the ask box.
  void askAbout(AskAbout about) => emit(
    state.copyWith(
      about: about,
      panelOpen: true,
      focusRequest: state.focusRequest + 1,
    ),
  );

  void clearAbout() => emit(state.copyWith(about: null));

  // --- picking words in the subtitles

  /// Picks [word], or unpicks it when it is already picked. Shift+clicking the
  /// same word twice leaves nothing selected.
  void pickWord(WordRef ref, Cue cue, String word) {
    final picked = Map.of(state.selected);
    if (picked.remove(ref) == null) picked[ref] = (cue: cue, word: word);
    emit(state.copyWith(selected: picked));
  }

  void clearSelection() => emit(state.copyWith(selected: const {}));

  // --- cards

  /// Posts the card for [term] as used in [cue] and starts making it, unless it
  /// was made before. The panel comes forward, because a card the learner asked
  /// for is what they then read.
  void postCard(Cue cue, String term, {required int? sourceId}) {
    final key = sourceId == null
        ? null
        : WordCardKey(sourceId: sourceId, cueIndex: cue.index, term: term);
    final held = key == null ? null : _cards.cached(key);
    emit(
      state.copyWith(
        entries: [
          ...state.entries,
          CardEntry(
            cue: cue,
            word: term,
            key: key,
            card: held,
            saved: held?.saved == true,
          ),
        ],
        panelOpen: true,
      ),
    );
    if (held == null && key != null) loadCard(state.entries.length - 1);
  }

  /// Makes the card for the entry at [at], or answers the one already made.
  /// What the card's own "Try again" calls.
  Future<void> loadCard(int at) async {
    if (isClosed || at < 0 || at >= state.entries.length) return;
    final entry = state.entries[at];
    if (entry is! CardEntry) return;
    final key = entry.key;
    // No source was loaded, so there is nothing to make a card from: the entry
    // says the card is being made and no answer will ever come for it, which is
    // what the line it replaced did too.
    if (key == null) return;

    final generation = _generation;
    final waiting = entry.copyWith(error: null);
    _replace(at, waiting);
    final result = await _cards.cardFor(key, rejected: entry.rejected);
    // The file was closed, or another was opened while this was in flight.
    if (isClosed || generation != _generation || at >= state.entries.length) {
      return;
    }
    switch (result) {
      case Left(value: final failure):
        _replace(at, waiting.copyWith(error: failure.message));
      case Right(value: final card):
        _replace(
          at,
          waiting.copyWith(card: card, saved: waiting.saved || card.saved),
        );
    }
  }

  /// The learner did not understand the card at [at]: it is made again, the
  /// model told which translation did not help.
  void askAgain(int at) {
    if (at < 0 || at >= state.entries.length) return;
    final entry = state.entries[at];
    if (entry is! CardEntry) return;
    final translation = entry.card?.translation;
    if (translation == null) return;
    _replace(at, entry.copyWith(card: null, rejected: translation));
    loadCard(at);
  }

  /// Playback reached [cue]. Every unknown word heard in it is posted once: the
  /// first time as the whole card, later times as a chip.
  void reachLine(Cue cue, Iterable<WordCard> shown, {required int? sourceId}) {
    final fresh = [
      for (final card in shown.where((card) => card.occursIn(cue.index)))
        if (_postedOccurrences.add('${card.id}:${cue.index}')) card,
    ];
    if (fresh.isEmpty) return;

    emit(
      state.copyWith(
        entries: [
          ...state.entries,
          for (final card in fresh) _entryFor(cue, card, sourceId),
        ],
      ),
    );
  }

  /// The first time a card's word is heard the learner gets the card; later
  /// times get a chip. Which of the two this is comes from the deck's own id.
  FeedEntry _entryFor(Cue cue, WordCard card, int? sourceId) {
    final id = card.id;
    if (id != null && _postedCards.add(id)) {
      return CardEntry(
        cue: cue,
        word: card.term,
        key: sourceId == null
            ? null
            : WordCardKey(
                sourceId: sourceId,
                cueIndex: cue.index,
                term: card.term,
              ),
        card: card,
        saved: card.saved,
      );
    }
    return SeenEntry(cue, card.term);
  }

  /// The card the learner saved, or unsaved: every copy of that card in the
  /// feed says so, as the card they all came from does.
  void markSaved(WordCardKey key, {required bool saved}) => emit(
    state.copyWith(
      entries: [
        for (final entry in state.entries)
          if (entry is CardEntry && entry.key == key)
            entry.copyWith(saved: saved)
          else
            entry,
      ],
    ),
  );

  /// Keeps a saved card as the one for that line and term, so clicking the word
  /// again says Saved without making the card a second time.
  void rememberSaved(CardEntry entry) {
    final key = entry.key;
    final card = entry.card;
    if (key == null || card == null) return;
    _cards.remember(key, card.copyWith(saved: true));
  }

  // --- the conversation

  /// Posts the question and the bubble its answer will be written into, carrying
  /// what it is about, and takes the chip away: it is part of the question now.
  void askQuestion(String question) => emit(
    state.copyWith(
      entries: [
        ...state.entries,
        ChatEntry(ChatMessage.user(question), askingAbout: state.about),
        ChatEntry(const ChatMessage.assistant(''), streaming: true),
      ],
      about: null,
    ),
  );

  /// Writes [text] into the answer being streamed. [streaming] false is how a
  /// finished or failed answer is shown; [error] is why it stopped, when it did
  /// not finish.
  void updateAnswer({
    required String text,
    String? error,
    bool streaming = true,
  }) {
    final at = _answeringAt;
    if (at < 0) return;
    _replace(
      at,
      (state.entries[at] as ChatEntry).copyWith(
        text: text,
        error: error,
        streaming: streaming,
      ),
    );
  }

  /// An answer that never started: nothing streams, and the bubble says why.
  void failAnswer(String message) =>
      updateAnswer(text: '', error: message, streaming: false);

  /// Where the answer being streamed is, or -1 when none is. There is only ever
  /// one: a question asked while an answer is coming is dropped.
  int get _answeringAt => state.entries.indexWhere(
    (entry) => entry is ChatEntry && entry.streaming,
  );

  void _replace(int at, FeedEntry entry) {
    if (at < 0 || at >= state.entries.length) return;
    emit(state.copyWith(entries: [...state.entries]..[at] = entry));
  }
}
