/// The player screen: the video, the side panel and the controls.
///
/// It is the composition point for one visit: the playback port draws the
/// frames, the session and controls cubits hold what the learner is watching,
/// and the subtitles, feed and chat cubits are told about it. What is left here
/// is the wire between them.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/title_bar.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/feed/presentation/widgets/feed_list.dart';
import 'package:learnflex/features/feed/presentation/widgets/feed_panel.dart';
import 'package:learnflex/features/player/domain/entities/marker.dart';
import 'package:learnflex/features/player/domain/entities/media_session.dart';
import 'package:learnflex/features/player/domain/repositories/video_file_picker.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/domain/usecases/pick_default_audio_track.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/controls_state.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_state.dart';
import 'package:learnflex/features/player/presentation/services/keyboard_shortcuts.dart';
import 'package:learnflex/features/player/presentation/services/window_fullscreen.dart';
import 'package:learnflex/features/player/presentation/widgets/control_bar.dart';
import 'package:learnflex/features/player/presentation/widgets/deck_and_transcription.dart';
import 'package:learnflex/features/player/presentation/widgets/playback_error_view.dart';
import 'package:learnflex/features/player/presentation/widgets/pre_watch.dart';
import 'package:learnflex/features/player/presentation/widgets/resume_prompt.dart';
import 'package:learnflex/features/player/presentation/widgets/video_stage.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/settings/presentation/provider_settings_dialog.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';
import 'package:learnflex/features/subtitles/domain/repositories/transcription_repository.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_state.dart';
import 'package:learnflex/features/subtitles/presentation/subtitle_labels.dart';
import 'package:learnflex/features/subtitles/presentation/widgets/subtitle_overlay.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:learnflex/features/word_cards/domain/repositories/deck_repository.dart';
import 'package:learnflex/features/word_cards/presentation/cubit/deck_cubit.dart';
import 'package:media_kit_video/media_kit_video.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.request,
    required this.player,
    required this.surface,
    required this.picker,
    required this.vocabulary,
    required this.decks,
    required this.transcriptions,
  });

  /// The file to open, and how the library asked for it to start.
  final PlayerRequest request;

  final VideoPlayerRepository player;

  /// The engine's own video surface, drawn by [VideoStage].
  final VideoController surface;

  final VideoFilePicker picker;
  final VocabularyRepository vocabulary;

  /// The pre-watch analysis of a source, and the speech recognition that can
  /// make one. The screen makes a cubit of each and hands it its port.
  final DeckRepository decks;
  final TranscriptionRepository transcriptions;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  /// The player's keys, registered for as long as the screen is on.
  late final KeyboardShortcuts shortcuts;

  /// The window's fullscreen, as the window answers it: the one way in, out and
  /// back to the truth.
  late final WindowFullscreen windowFullscreen;

  /// The controls, kept for the screen's going: the window outlives the visit,
  /// so leaving it windowed is the last thing this screen does.
  late final ControlsCubit _controls;

  /// The pre-watch analysis of the loaded source, and the speech recognition
  /// that can make one. Each belongs to one source or one file, so the screen
  /// makes it, hands the tree below, and throws it away with that source or
  /// that file.
  DeckCubit? deck;
  TranscriptionCubit? transcription;

  /// The learner's saved words from the open file, which the timeline marks.
  List<VocabEntry> savedHere = const [];

  /// The most saved words one file's timeline asks for: the sidecar's page cap.
  static const _mostSaved = 500;

  /// The line playback was last in, so entering a new one is noticed once.
  int lastCue = _noCue;

  /// No line has been entered yet.
  static const _noCue = -1;
  StreamSubscription<Duration>? lineWatch;

  PlaybackCubit get playback => context.read<PlaybackCubit>();

  /// The subtitles of the open file: the sources, the cues of each line, the
  /// shift, and what the status line says.
  SubtitlesCubit get sub => context.read<SubtitlesCubit>();

  /// The side panel: the cards and the conversation, the picked words, and what
  /// the next question is about.
  FeedCubit get feed => context.read<FeedCubit>();

  /// The answer being written to the question the learner just asked.
  ChatCubit get chat => context.read<ChatCubit>();

  @override
  void initState() {
    super.initState();
    _controls = context.read<ControlsCubit>();
    windowFullscreen = WindowFullscreen(_controls)..listen();
    shortcuts = KeyboardShortcuts(
      context: context,
      playback: playback,
      subtitles: sub,
      feed: feed,
      controls: _controls,
      windowFullscreen: windowFullscreen,
      onQuizAnswer: answerQuizKey,
      onTranslateLine: translateLine,
    )..register();
    lineWatch = widget.player.position.listen(onPosition);
    open(widget.request);
  }

  @override
  void dispose() {
    windowFullscreen.stop();
    // The window outlives the visit, so no screen after this one inherits a
    // fullscreen window: it goes back to the windowed window it was. Asked of
    // the controls rather than of the window, because the controls go with
    // this screen and the request has to be out before they do.
    unawaited(_controls.leaveFullscreen());
    // The bar is the window's too: it comes back for whatever screen follows
    // this one, once this frame is done.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => titleBarShown.value = true,
    );
    shortcuts.unregister();
    lineWatch?.cancel();
    unawaited(deck?.close());
    unawaited(transcription?.cancel());
    unawaited(transcription?.close());
    super.dispose();
  }

  /// A file opened from the player itself: no saved position is asked for, and
  /// the pre-watch screen comes first.
  PlayerRequest _watching(String path) =>
      (path: path, resume: null, prewatch: true);

  /// Opens a file. Everything the last one left goes, and the session starts;
  /// the sidecar's answer comes back as [PlaybackState.session].
  void open(PlayerRequest request) {
    unawaited(deck?.close());
    unawaited(transcription?.cancel());
    unawaited(transcription?.close());
    setState(() {
      deck = null;
      transcription = null;
      savedHere = const [];
      lastCue = _noCue;
    });
    sub.clear();
    feed.clear();
    unawaited(playback.open(request));
  }

  /// The sidecar has answered for the open file: the two lines are chosen and
  /// loaded, the pre-watch analysis starts on them, and speech recognition is
  /// ready to make subtitles for a file that has none.
  void onSession(MediaSession session) {
    final learner = context.read<ProfilesCubit>().state.active;
    final audioLanguage = const PickDefaultAudioTrack()
        .call(
          widget.player.now.audioTracks,
          targetLang: learner.targetLang,
          nativeLang: learner.nativeLang,
        )
        ?.language;
    setState(() {
      transcription = TranscriptionCubit(
        widget.transcriptions,
        mediaId: session.mediaId,
      );
    });
    unawaited(loadSaved(session.mediaId));
    unawaited(
      followDeck(
        sub.sourcesLoaded(
          session.sources,
          offset: session.subtitleOffset,
          targetLang: learner.targetLang,
          nativeLang: learner.nativeLang,
          audioLanguage: audioLanguage,
          mediaId: session.mediaId,
        ),
      ),
    );
  }

  /// Throws away the analysis of the source that is no longer on screen: its
  /// quiz, its cards and its timeline markers all belong to one source.
  void closeDeck() {
    final d = deck;
    if (d == null) return;
    unawaited(d.close());
    setState(() => deck = null);
  }

  /// Keeps the pre-watch analysis with the main line: what it throws away now,
  /// and what it starts when the cues arrive. [pending] answers null when
  /// nothing was loaded or the reply was stale, and then nothing is started.
  Future<void> followDeck(Future<LoadedCues?> pending) async {
    closeDeck();
    final loaded = await pending;
    // No id on the answer means the track was still being read when it was
    // dropped, and a track with no lines has nothing to analyse.
    if (!mounted || loaded == null || loaded.sourceId == null) return;
    if (loaded.cues.isEmpty) return;
    startDeck(loaded.sourceId!);
  }

  /// Analyses the cues that have just arrived, unless they are stale by the time
  /// this runs — another source chosen, or the file closed.
  void startDeck(int sourceId) {
    if (sub.state.sourceId != sourceId) return;
    final d = DeckCubit(widget.decks, sourceId: sourceId);
    setState(() => deck = d);
    // Started past the pre-watch screen: the quiz is over, so translate as
    // Start watching would have.
    d.start().then((_) {
      if (!playback.state.prewatch && d.state.status != DeckStatus.done) {
        unawaited(d.translate());
      }
    });
  }

  /// Reads the saved words of [mediaId] for the timeline. A failed read leaves
  /// the timeline with the deck's words alone.
  Future<void> loadSaved(String mediaId) async {
    final result = await widget.vocabulary.search(
      VocabularyFilter(mediaId: mediaId),
      limit: _mostSaved,
      offset: 0,
    );
    if (!mounted || mediaId != this.mediaId) return;
    if (result case Right(value: (:final entries, total: _))) {
      setState(() => savedHere = entries);
    }
  }

  /// A marker at every occurrence of every card whose word isn't known, and at the line of
  /// every saved word the deck doesn't hold, at player time. A deck card whose word is saved
  /// is marked saved.
  List<Marker> get markers {
    final shown = deck?.state.shown.toList() ?? const [];
    final offset = sub.state.offset;
    final savedLemmas = {for (final e in savedHere) e.lemma};
    final deckLemmas = {for (final c in shown) c.lemma};
    return [
      for (final c in shown)
        for (final o in c.occurrences)
          (
            at: o.start + offset,
            term: c.term,
            expression: c.expression,
            saved: c.saved || savedLemmas.contains(c.lemma),
          ),
      for (final e in savedHere)
        if (e.start != null && !deckLemmas.contains(e.lemma))
          (
            at: e.start! + offset,
            term: e.term,
            expression: e.kind != 'word',
            saved: true,
          ),
    ];
  }

  /// Notices playback entering a line and posts the cards of its unknown words.
  ///
  /// It stays on the screen because it is the one place the three of them meet:
  /// where playback is, which lines are loaded, and what the feed should show.
  void onPosition(Duration p) {
    final cues = sub.state.cues;
    final t = p - sub.state.offset;
    final i = lastStarted(cues, t);
    if (i == lastCue) return;
    lastCue = i;
    if (i >= 0 && !playback.state.prewatch && t < cues[i].end) {
      reachLine(cues[i]);
    }
  }

  /// First time a card's word is heard: the full card. Later occurrences: a "seen again" chip.
  /// Each occurrence is posted once, so seeking back over a scene doesn't repeat it.
  void reachLine(Cue cue) {
    final shown = deck?.state.shown;
    if (shown == null) return;
    final here = shown.where((card) => card.occursIn(cue.index));
    // A line with a word the learner does not know is worth stopping on, even
    // when every one of them has been posted already.
    if (here.isEmpty) return;
    if (playback.state.preferences.pauseOnUnknown &&
        widget.player.now.playing) {
      unawaited(widget.player.pause());
    }
    feed.reachLine(cue, here, sourceId: sub.state.sourceId);
  }

  /// New speech-recognition subtitles: load them as the main line, which also
  /// lists them in the tracks menu. The recognition says it is done by putting
  /// the track in its own state, so this is the only thing watching for it.
  void onTranscribed(SubtitleSource source) => unawaited(
    followDeck(sub.selectSource(source, mediaId: mediaId, at: playhead)),
  );

  /// What the recognition is doing is said under the title, beside the
  /// subtitles' own status: from the reader's side it is the same job.
  void onTranscriptionProgress(TranscriptionState state) {
    if (!mounted) return;
    final failure = transcriptionFailure(context.l10n, state);
    if (failure != null) {
      sub.speechFailed(failure);
    } else if (state.running) {
      sub.speechRunning(transcriptionLabel(context.l10n, state));
    }
  }

  String? get mediaId => playback.state.session?.mediaId;

  void replayCue(Cue cue) {
    unawaited(widget.player.seek(cue.start + sub.state.offset));
    unawaited(widget.player.play());
  }

  /// Answer a quiz card: true for "I know this", false for "I don't".
  void answerQuiz(WordCard card, bool known) =>
      unawaited(deck?.answer(card.lemma, _statusOf(known)));

  /// "I know this" from the feed's card, where only the word is in hand.
  void markKnown(String lemma) =>
      unawaited(deck?.answer(lemma, WordStatus.known));

  static WordStatus _statusOf(bool known) =>
      known ? WordStatus.known : WordStatus.unknown;

  /// The K and D keys, and the arrows, while the pre-watch screen is up: the
  /// next card the learner has not answered. Answers false when the quiz is
  /// over, so the key is left to the screen behind the screen.
  bool answerQuizKey(bool known) {
    final next = deck?.state.unanswered.firstOrNull;
    if (next == null) return false;
    answerQuiz(next, known);
    return true;
  }

  /// Start watching or Skip quiz: either way the quiz is over, so the words marked unknown
  /// get translated and nothing else.
  void startWatching() {
    unawaited(deck?.translate());
    unawaited(playback.startWatching());
  }

  /// Asks the OS for a subtitle file and loads it. Cancelling changes nothing.
  Future<void> loadSubtitleFile() => followDeck(
    sub.loadExternalSubtitleFile(
      (subtitles: context.l10n.subtitles, allFiles: context.l10n.allFiles),
      mediaId: mediaId,
      at: playhead,
    ),
  );

  /// The playback position used when selecting a subtitle source.
  Duration get playhead => widget.player.positionNow - sub.state.offset;

  /// The tracks menu's main line, or null for none at all.
  Future<void> selectSource(SubtitleSource? s) =>
      followDeck(sub.selectSource(s, mediaId: mediaId, at: playhead));

  /// Selects the native subtitle track.
  void selectNative(SubtitleSource? s) =>
      unawaited(sub.selectNative(s, mediaId: mediaId, at: playhead));

  /// Back to the library once the position is saved, so the library shows it.
  Future<void> backToLibrary() async {
    await playback.pauseAndSave();
    if (mounted) await Navigator.of(context).maybePop();
  }

  /// [ and ]: move the cues by so many milliseconds — the delta, not the total.
  void shiftSubtitles(int ms) =>
      unawaited(sub.shiftOffset(ms, mediaId: mediaId));

  /// R / S: back to the start of the line being heard (or the last one), optionally at 0.75×.
  void replayLine({bool slow = false}) => playback.replayLine(
    cues: sub.state.cues,
    offset: sub.state.offset,
    slow: slow,
  );

  /// The gear: playback stops before the dialog is over the film, and the
  /// dialog's own failures are said inside it.
  Future<void> openSettings() async {
    await widget.player.pause();
    if (!mounted) return;
    await showProviderSettingsDialog(context);
  }

  /// The words screen is not the player: the window goes back to the windowed
  /// window it was before that screen is put over this one.
  Future<void> openVocabulary() async {
    await widget.player.pause();
    await windowFullscreen.leave();
    if (!mounted) return;
    await Navigator.of(context).pushNamed(Routes.vocabulary);
  }

  /// Click: post the word's card (made on demand, cached per line and word).
  /// Shift+click: add the word to or remove it from the "Ask about this" selection,
  /// pausing so the line stays while words are picked. A drag across words posts one
  /// card for the phrase, through [postCard].
  void onWord(Cue cue, String word, int line, int token) {
    if (HardwareKeyboard.instance.isShiftPressed) {
      unawaited(widget.player.pause());
      feed.pickWord(WordRef(cue.index, line, token), cue, word);
      return;
    }
    postCard(cue, word);
  }

  /// Posts the card for [term] as used in [cue]: a word, picked words or a whole line.
  void postCard(Cue cue, String term) {
    unawaited(widget.player.pause()); // pausing on click is always on for now
    feed.postCard(cue, term, sourceId: sub.state.sourceId);
  }

  /// Save: the card and its line go into the vocabulary, which the sidecar copies.
  /// The card is marked saved at once and marked back if the save fails, and the
  /// answer is kept so that clicking the same word again says Saved.
  Future<void> saveCard(CardEntry entry) async {
    final key = entry.key, card = entry.card;
    if (key == null || card == null) return;
    feed.markSaved(key, saved: true);
    final result = await widget.vocabulary.saveCard(
      sourceId: key.sourceId,
      cueIndex: entry.cue.index,
      card: card,
    );
    if (!mounted) return;
    if (result case Left(value: final failure)) {
      feed.markSaved(key, saved: false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.couldntSaveWord(entry.word, failure.message),
          ),
        ),
      );
      return;
    }
    feed.rememberSaved(entry);
    if (result case Right(value: final saved)) {
      setState(() => savedHere = [...savedHere, saved]);
    }
  }

  /// One card for the picked words together, read in the line of the first.
  void translateSelection() {
    final words = feed.state.pickedWords;
    feed.clearSelection();
    postCard(words.first.cue, words.map((w) => w.word).join(' '));
  }

  /// C: one card for the whole line being heard (or the last one).
  void translateLine() {
    final cues = sub.state.cues;
    final i = lastStarted(cues, widget.player.positionNow - sub.state.offset);
    if (i >= 0) postCard(cues[i], cues[i].text.replaceAll('\n', ' '));
  }

  void askAboutSelection() {
    final words = feed.state.pickedWords;
    final line = words.first.cue.text.replaceAll('\n', ' ');
    feed.clearSelection();
    askAbout(words.map((w) => w.word).join(' '), line);
  }

  /// A question about [words] as they were heard in [line], and the ask box.
  void askAbout(String words, String line) {
    unawaited(widget.player.pause());
    feed.askAbout(AskAbout(words: words, line: line));
  }

  /// A card's own "Ask more": the same, for its term in its own line.
  void askAboutCard(CardEntry entry) => askAbout(
    entry.card?.term ?? entry.word,
    entry.cue.text.replaceAll('\n', ' '),
  );

  /// The learner pressed send. The question and the bubble its answer will be
  /// written into go into the feed; the answer itself is asked for, streamed.
  /// The box only lets a question through when no answer is coming, so this is
  /// never called for one that would be dropped.
  void askQuestion(String question) {
    unawaited(widget.player.pause());
    final about = feed.state.about;
    feed.askQuestion(question);
    final id = mediaId;
    if (id == null) {
      // The file has not finished opening, so there is nothing to ask about.
      feed.failAnswer(context.l10n.stillReading);
      return;
    }
    chat.ask(
      mediaId: id,
      sourceId: sub.state.sourceId,
      position:
          widget.player.positionNow -
          sub.state.offset, // cue time, as on screen
      question: question,
      about: about,
      cues: sub.state.cues,
    );
  }

  /// A: pause, open the panel, put the caret in the ask box.
  void ask() {
    unawaited(widget.player.pause());
    feed.focusAskBox();
  }

  Future<void> pick() async {
    final picked = await widget.picker.pick((
      videoFiles: context.l10n.videoFiles,
      allFiles: context.l10n.allFiles,
    ));
    if (picked != null && mounted) open(_watching(picked));
  }

  @override
  Widget build(BuildContext context) {
    final learner = context.watch<ProfilesCubit>().state.active;
    final session = context.watch<PlaybackCubit>().state;
    final controls = context.watch<ControlsCubit>().state;
    final sub = context.watch<SubtitlesCubit>().state;
    final panel = context.watch<FeedCubit>().state;
    final status = subtitleStatusLine(context.l10n, sub.status);
    const inset = AppSize.inset;
    // Where the content the panel would cover stops: the panel's width and the
    // clearance that keeps it clear. The feed follows the controls, so while
    // they are auto-hidden it leaves that width to the video, toggle and all.
    final feedShown = panel.panelOpen && controls.visible;
    final besidePanel = feedShown
        ? AppSize.panelWidth + inset + AppSize.controlButton
        : AppSize.layoutInset;
    final titleRight = feedShown
        ? besidePanel
        : controls.visible
        ? inset + AppSize.controlButton + AppScale.s14
        : inset;
    final feedActions = FeedActions(
      nativeRtl: Languages.isRtl(learner.nativeLang),
      onReplay: replayCue,
      onAskMore: askAboutCard,
      onRetry: feed.loadCard,
      onAskAgain: feed.askAgain,
      onSave: saveCard,
      onKnown: markKnown,
    );
    return BlocListener<ControlsCubit, ControlsState>(
      // The app's title bar is above every screen, so it cannot reach this
      // screen's controls: it is told when the chrome goes and comes back.
      listenWhen: (before, after) => before.visible != after.visible,
      listener: (_, state) => titleBarShown.value = state.visible,
      child: BlocListener<PlaybackCubit, PlaybackState>(
        listenWhen: (before, after) => before.session != after.session,
        listener: (_, state) {
          final session = state.session;
          if (session != null) onSession(session);
        },
        child: DeckAndTranscription(
          deck: deck,
          transcription: transcription,
          onTranscribed: onTranscribed,
          onProgress: onTranscriptionProgress,
          onDeckChanged: () => setState(() {}),
          child: FocusScope(
            autofocus: true,
            onKeyEvent: shortcuts.onFocusKey,
            child: Scaffold(
              body: MouseRegion(
                onHover: (_) => context.read<ControlsCubit>().wake(),
                // The pointer goes with the rest of the chrome, so the picture
                // is all that is left of the window.
                cursor: controls.idle
                    ? SystemMouseCursors.none
                    : MouseCursor.defer,
                child: Stack(
                  children: [
                    // Double-click on the picture, as mpv does: the window
                    // goes fullscreen, and again: back to the window it was.
                    // Nothing open means no picture to give the window to.
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onDoubleTap: session.path == null
                            ? null
                            : () => unawaited(windowFullscreen.toggle()),
                        child: VideoStage(
                          controller: widget.surface,
                          rotate: session.session?.rotate ?? 0,
                          opened: session.path != null,
                          onPick: pick,
                        ),
                      ),
                    ),
                    // The header goes with the controls, kept mounted like
                    // the feed below so it returns in place.
                    Positioned(
                      top: inset,
                      left: AppSize.layoutInset,
                      right: titleRight,
                      child: Visibility(
                        visible: controls.visible,
                        maintainState: true,
                        child: Row(
                          children: [
                            GlassPanel(
                              radius: AppRadii.control,
                              child: CtlButton(
                                label: context.l10n.backToLibrary,
                                onPressed: backToLibrary,
                                child: const Icon(AppIcons.back),
                              ),
                            ),
                            const SizedBox(width: AppScale.s8),
                            GlassPanel(
                              radius: AppRadii.control,
                              child: CtlButton(
                                label: context.l10n.vocabulary,
                                onPressed: openVocabulary,
                                child: const Icon(
                                  AppIcons.bookmarks,
                                  size: AppSize.controlIconSmall,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppScale.s14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    session.title.isEmpty
                                        ? context.l10n.noFileOpen
                                        : session.title,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.semiBold(
                                      size: AppFontSize.s20,
                                      color: ColorManager.white,
                                    ),
                                  ),
                                  if (status.isNotEmpty)
                                    Text(
                                      status,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.muted,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (session.resumeOffer case final offered?)
                      Positioned(
                        left: AppSize.layoutInset,
                        top: AppScale.s100,
                        child: Visibility(
                          visible: controls.visible,
                          maintainState: true,
                          child: ResumePrompt(
                            at: offered,
                            onAnswer: (resume) =>
                                unawaited(playback.answerResume(resume)),
                          ),
                        ),
                      ),
                    if (session.prewatch && session.path != null)
                      Positioned.fill(
                        left: AppSize.layoutInset,
                        right: besidePanel,
                        child: Center(
                          child: SingleChildScrollView(
                            child: PreWatch(
                              cues: sub.cues,
                              discovering: session.session == null,
                              player: widget.player,
                              targetLang: learner.targetLang,
                              nativeLang: learner.nativeLang,
                              onRetrySubtitles: () => unawaited(
                                followDeck(
                                  this.sub.selectSource(
                                    sub.source,
                                    mediaId: mediaId,
                                    at: playhead,
                                  ),
                                ),
                              ),
                              onSource: (s) => unawaited(selectSource(s)),
                              onAnswer: answerQuiz,
                              onStart: startWatching,
                              onSettings: openSettings,
                              onRestartAnalysis: () => unawaited(deck?.start()),
                              onStartTranscription: () =>
                                  unawaited(transcription?.start()),
                              onCancelTranscription: () =>
                                  unawaited(transcription?.cancel()),
                              whisperModel: session.preferences.whisperModel,
                              onWhisperModel: playback.setWhisperModel,
                            ),
                          ),
                        ),
                      ),
                    if (session.error case final error?
                        when !session.errorDismissed)
                      Positioned.fill(
                        right: besidePanel,
                        child: Center(
                          child: PlaybackErrorView(
                            error: error,
                            probe: session.probe,
                            onOpenOther: pick,
                            onDismiss: playback.dismissError,
                          ),
                        ),
                      ),
                    // Beside the panel, above the control bar: never covered.
                    Positioned(
                      left: AppSize.layoutInset,
                      right: besidePanel,
                      bottom: AppSize.subtitleBottom,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (panel.selected.isNotEmpty)
                            Visibility(
                              visible: controls.visible,
                              maintainState: true,
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppScale.s10,
                                ),
                                child: GlassPanel(
                                  radius: AppRadii.control,
                                  padding: const EdgeInsets.fromLTRB(
                                    AppScale.s6,
                                    AppScale.s2,
                                    AppScale.s2,
                                    AppScale.s2,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TextButton.icon(
                                        onPressed: askAboutSelection,
                                        icon: const Icon(
                                          AppIcons.chat,
                                          size: AppScale.s18,
                                        ),
                                        label: Text(context.l10n.askAboutThis),
                                      ),
                                      TextButton.icon(
                                        onPressed: translateSelection,
                                        icon: const Icon(
                                          AppIcons.translate,
                                          size: AppScale.s18,
                                        ),
                                        label: Text(
                                          context.l10n.translateSelection,
                                        ),
                                      ),
                                      CtlButton(
                                        label: context.l10n.clearSelection,
                                        onPressed: feed.clearSelection,
                                        child: const Icon(
                                          AppIcons.close,
                                          size: AppScale.s18,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          if (!session.prewatch) // the pre-watch panel would sit on top of the lines
                            SubtitleOverlay(
                              player: widget.player,
                              selected: panel.selected.keys.toSet(),
                              onWord: onWord,
                              onPhrase: postCard,
                              onSelecting: () =>
                                  unawaited(widget.player.pause()),
                            ),
                        ],
                      ),
                    ),
                    // The panel sits in the column above the bar, so the bar can
                    // run the whole width and never pass under the panel. The
                    // panel's own bar keeps its toggle in one place, open or shut.
                    // While the controls are auto-hidden the panel goes with them,
                    // kept mounted underneath so its draft and scroll place stay
                    // where they were when it returns.
                    Positioned(
                      left: AppSize.layoutInset,
                      right: AppSize.layoutInset,
                      top: inset,
                      bottom: AppSize.layoutInset,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.topRight,
                              child: Visibility(
                                visible: controls.visible,
                                maintainState: true,
                                child: SizedBox(
                                  width: panel.panelOpen
                                      ? AppSize.panelWidth
                                      : null,
                                  child: FeedPanel(
                                    actions: feedActions,
                                    onAsk: askQuestion,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSize.panelBarGap),
                          MouseRegion(
                            onEnter: (_) =>
                                context.read<ControlsCubit>().over(true),
                            onExit: (_) =>
                                context.read<ControlsCubit>().over(false),
                            child: AnimatedOpacity(
                              opacity: controls.visible ? 1 : 0,
                              duration: AppMotion.quick,
                              child: IgnorePointer(
                                ignoring: !controls.visible,
                                child: ControlBar(
                                  player: widget.player,
                                  loop: controls.loop,
                                  fullscreen: controls.fullscreen,
                                  onAbLoop: context
                                      .read<ControlsCubit>()
                                      .cycleLoop,
                                  onFullscreen: () =>
                                      unawaited(windowFullscreen.toggle()),
                                  sources: sub.sources,
                                  source: sub.source,
                                  onSource: selectSource,
                                  onLoadFile: loadSubtitleFile,
                                  onSpeech:
                                      transcription == null ||
                                          transcription!.state.running
                                      ? null
                                      : () => unawaited(transcription?.start()),
                                  nativeSource: sub.nativeSource,
                                  onNative: selectNative,
                                  onReplay: replayLine,
                                  onTranslateLine: translateLine,
                                  markers: markers,
                                  pauseOnUnknown:
                                      session.preferences.pauseOnUnknown,
                                  onPauseOnUnknown:
                                      playback.togglePauseOnUnknown,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
