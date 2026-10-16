/// The player screen: the video, the side panel and the controls.
///
/// It is the composition point for one visit: the playback port draws the
/// frames, the session and controls cubits hold what the learner is watching,
/// and the subtitles, feed and chat cubits are told about it. What is left here
/// is the wire between them.
library;

import 'dart:async';

import 'package:flutter/material.dart';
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
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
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
import 'package:learnflex/features/player/presentation/cubit/controls_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_cubit.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_state.dart';
import 'package:learnflex/features/player/presentation/widgets/control_bar.dart';
import 'package:learnflex/features/player/presentation/widgets/playback_error_view.dart';
import 'package:learnflex/features/player/presentation/widgets/resume_prompt.dart';
import 'package:learnflex/features/player/presentation/widgets/video_stage.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/profile_picker.dart';
import 'package:learnflex/features/profiles/presentation/widgets/profile_avatar.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/subtitle_labels.dart';
import 'package:learnflex/features/subtitles/presentation/widgets/subtitle_overlay.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'analysis.dart';
import 'prewatch.dart';
import 'settings_screen.dart';
import 'speech.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.request,
    required this.sidecar,
    required this.player,
    required this.surface,
    required this.picker,
    required this.vocabulary,
  });

  /// The file to open, and how the library asked for it to start.
  final PlayerRequest request;

  /// Read by the provider settings dialog, which still posts to the sidecar
  /// itself; everything else this screen needs goes through a port.
  final SidecarClient sidecar;

  final VideoPlayerRepository player;

  /// The engine's own video surface, drawn by [VideoStage].
  final VideoController surface;

  final VideoFilePicker picker;
  final VocabularyRepository vocabulary;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  /// The pre-watch analysis of the loaded source, and the speech recognition
  /// that can make one. Both are the deck's, not the session's.
  Analysis? analysis;
  Speech? speech;

  /// The line playback was last in, so entering a new one is noticed once.
  int lastCue = -1;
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
    HardwareKeyboard.instance.addHandler(onKey);
    lineWatch = widget.player.position.listen(onPosition);
    open(widget.request);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(onKey);
    lineWatch?.cancel();
    analysis?.close();
    speech?.cancel();
    speech?.dispose();
    super.dispose();
  }

  /// A file opened from the player itself: no saved position is asked for, and
  /// the pre-watch screen comes first.
  PlayerRequest _watching(String path) =>
      (path: path, resume: null, prewatch: true);

  /// Opens a file. Everything the last one left goes, and the session starts;
  /// the sidecar's answer comes back as [PlaybackState.session].
  void open(PlayerRequest request) {
    analysis?.close();
    speech?.cancel();
    speech?.dispose();
    setState(() {
      analysis = null;
      speech = null;
      lastCue = -1;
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
    setState(() {
      speech =
          Speech(widget.sidecar, session.mediaId, context.l10n, onSpeechDone)
            ..addListener(onSpeechProgress);
    });
    unawaited(
      followAnalysis(
        sub.sourcesLoaded(
          session.sources,
          offset: session.subtitleOffset,
          targetLang: learner.targetLang,
          nativeLang: learner.nativeLang,
          mediaId: session.mediaId,
        ),
      ),
    );
  }

  /// Throws away the analysis of the source that is no longer on screen: its
  /// quiz, its cards and its timeline markers all belong to one source.
  void closeAnalysis() {
    final a = analysis;
    if (a == null) return;
    a.close();
    setState(() => analysis = null);
  }

  /// Keeps the pre-watch analysis with the main line: what it throws away now,
  /// and what it starts when the cues arrive. [pending] answers null when
  /// nothing was loaded or the reply was stale, and then nothing is started.
  Future<void> followAnalysis(Future<LoadedCues?> pending) async {
    closeAnalysis();
    final loaded = await pending;
    if (!mounted || loaded == null || loaded.cues.isEmpty) return;
    startAnalysis(loaded.sourceId);
  }

  /// Analyses the cues that have just arrived, unless they are stale by the time
  /// this runs — another source chosen, or the file closed.
  void startAnalysis(int sourceId) {
    if (sub.state.sourceId != sourceId) return;
    final a = Analysis(widget.sidecar, sourceId);
    a.addListener(() {
      if (mounted) setState(() {});
    });
    setState(() => analysis = a);
    // Started past the pre-watch screen: the quiz is over, so translate as
    // Start watching would have.
    a.start().then((_) {
      if (!playback.state.prewatch && a.status != 'done') a.translate();
    });
  }

  /// A marker at every occurrence of every card whose word isn't known, at player time.
  List<Marker> get markers {
    final a = analysis;
    if (a == null) return const [];
    final offset = sub.state.offset;
    return [
      for (final c in a.shown)
        for (final o in c.occurrences)
          (at: o.start + offset, term: c.term, expression: c.expression),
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
    final a = analysis;
    if (a == null) return;
    final here = a.shown.where((card) => card.occursIn(cue.index));
    // A line with a word the learner does not know is worth stopping on, even
    // when every one of them has been posted already.
    if (here.isEmpty) return;
    if (playback.state.preferences.pauseOnUnknown && widget.player.now.playing) {
      unawaited(widget.player.pause());
    }
    feed.reachLine(cue, here, sourceId: sub.state.sourceId);
  }

  /// New speech-recognition subtitles: load them as the main line, which also
  /// lists them in the tracks menu.
  void onSpeechDone(SubtitleSource s) =>
      unawaited(followAnalysis(sub.selectSource(s, mediaId: mediaId)));

  void onSpeechProgress() {
    final s = speech;
    if (!mounted || s == null) return;
    final error = s.error;
    if (error != null) {
      sub.speechFailed(error);
    } else if (s.running) {
      sub.speechRunning(s.label);
    }
  }

  String? get mediaId => playback.state.session?.mediaId;

  void replayCue(Cue cue) {
    unawaited(widget.player.seek(cue.start + sub.state.offset));
    unawaited(widget.player.play());
  }

  /// Answer a quiz card: true for "I know this", false for "I don't".
  void answerQuiz(WordCard card, bool known) =>
      analysis?.setStatus(card.lemma, known ? 'known' : 'unknown');

  /// Start watching or Skip quiz: either way the quiz is over, so the words marked unknown
  /// get translated and nothing else.
  void startWatching() {
    analysis?.translate();
    unawaited(playback.startWatching());
  }

  /// Asks the OS for a subtitle file and loads it. Cancelling changes nothing.
  Future<void> loadSubtitleFile() => followAnalysis(
    sub.loadExternalSubtitleFile((
      subtitles: context.l10n.subtitles,
      allFiles: context.l10n.allFiles,
    ), mediaId: mediaId),
  );

  /// The tracks menu's main line, or null for none at all.
  Future<void> selectSource(SubtitleSource? s) =>
      followAnalysis(sub.selectSource(s, mediaId: mediaId));

  /// The tracks menu's second line, which never touches the status line and
  /// never starts an analysis.
  void selectNative(SubtitleSource? s) =>
      unawaited(sub.selectNative(s, mediaId: mediaId));

  /// Back to the library once the position is saved, so the library shows it.
  Future<void> backToLibrary() async {
    await playback.pauseAndSave();
    if (mounted) await Navigator.of(context).maybePop();
  }

  void stepFrame() => unawaited(widget.player.stepFrame());

  /// [ and ]: move the cues by so many milliseconds — the delta, not the total.
  void shiftSubtitles(int ms) =>
      unawaited(sub.shiftOffset(ms, mediaId: mediaId));

  /// R / S: back to the start of the line being heard (or the last one), optionally at 0.75×.
  void replayLine({bool slow = false}) => playback.replayLine(
    cues: sub.state.cues,
    offset: sub.state.offset,
    slow: slow,
  );

  Future<void> openSettings() async {
    await widget.player.pause();
    if (!mounted) return;
    try {
      await showProviderSettings(context, widget.sidecar);
    } catch (e) {
      debugPrint('settings: $e');
    }
  }

  Future<void> openVocabulary() async {
    await widget.player.pause();
    if (!mounted) return;
    await Navigator.of(context).pushNamed(Routes.vocabulary);
  }

  /// Another learner: the open file starts over for them (new deck, cards and languages).
  Future<void> switchProfile() async {
    await widget.player.pause();
    if (!mounted) return;
    final profiles = context.read<ProfilesCubit>();
    final before = profiles.state.activeId;
    final picked = await showProfilePicker(context);
    if (picked == null || picked.id == before || !mounted) return;
    feed.forgetCards(); // cards are written for a learner's languages and level
    final path = playback.state.path;
    if (path != null) {
      open(_watching(path));
    } else {
      setState(() {});
    }
  }

  /// Click: post the word's card (made on demand, cached per line and word).
  /// Shift+click: add the word to or remove it from the "Ask about this" selection.
  void onWord(Cue cue, String word, int line, int token) {
    if (HardwareKeyboard.instance.isShiftPressed) {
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
  void askAboutCard(CardEntry entry) =>
      askAbout(entry.card?.term ?? entry.word, entry.cue.text.replaceAll('\n', ' '));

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
      position: widget.player.positionNow - sub.state.offset, // cue time, as on screen
      question: question,
      about: about,
    );
  }

  /// A: pause, open the panel, put the caret in the ask box.
  void ask() {
    unawaited(widget.player.pause());
    feed.focusAskBox();
  }

  /// Player shortcuts (SPEC › Keyboard shortcuts). Runs before the focus tree, so a
  /// focused button can't swallow Space; stays out of the way while typing or in a menu.
  bool onKey(KeyEvent e) {
    if (e is KeyUpEvent || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return false;
    }
    final key = e.logicalKey;
    // The focused node belongs to a Focus inside EditableText, hence the ancestor lookup.
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused?.findAncestorStateOfType<EditableTextState>() != null) {
      if (key != LogicalKeyboardKey.escape) return false;
      FocusManager.instance.primaryFocus!.unfocus();
      return true;
    }
    final repeat = e is KeyRepeatEvent;
    if (playback.state.prewatch) {
      final next = analysis?.unanswered.firstOrNull;
      final known = switch (key) {
        LogicalKeyboardKey.keyK || LogicalKeyboardKey.arrowRight => true,
        LogicalKeyboardKey.keyD || LogicalKeyboardKey.arrowLeft => false,
        _ => null,
      };
      if (known == null || next == null || repeat) return false;
      answerQuiz(next, known);
      return true;
    }
    final VoidCallback? action = switch (key) {
      LogicalKeyboardKey.arrowLeft => () =>
        unawaited(playback.seekBy(const Duration(seconds: -5))),
      LogicalKeyboardKey.arrowRight => () =>
        unawaited(playback.seekBy(const Duration(seconds: 5))),
      LogicalKeyboardKey.bracketLeft => () => shiftSubtitles(-100),
      LogicalKeyboardKey.bracketRight => () => shiftSubtitles(100),
      _ when repeat => null,
      LogicalKeyboardKey.space => () => unawaited(widget.player.playOrPause()),
      LogicalKeyboardKey.keyA => ask,
      LogicalKeyboardKey.keyT => feed.togglePanel,
      LogicalKeyboardKey.keyF => () =>
        unawaited(context.read<ControlsCubit>().toggleFullscreen()),
      LogicalKeyboardKey.keyR => replayLine,
      LogicalKeyboardKey.keyC => translateLine,
      LogicalKeyboardKey.keyS => () => replayLine(slow: true),
      LogicalKeyboardKey.keyB => sub.toggleBlur,
      LogicalKeyboardKey.keyL => sub.toggleNativeLine,
      LogicalKeyboardKey.escape => () =>
        unawaited(context.read<ControlsCubit>().leaveFullscreen()),
      _ => null,
    };
    action?.call();
    return action != null;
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
    // The control bar stops short of the panel so the panel's column stays clear.
    final besidePanel = panel.panelOpen
        ? AppSize.panelWidth + inset + AppSize.controlButton
        : AppSize.layoutInset;
    final feedActions = FeedActions(
      nativeRtl: Languages.isRtl(learner.nativeLang),
      onReplay: replayCue,
      onAskMore: askAboutCard,
      onRetry: feed.loadCard,
      onSave: saveCard,
      onKnown: (lemma) => analysis?.setStatus(lemma, 'known'),
    );
    return BlocListener<PlaybackCubit, PlaybackState>(
      listenWhen: (before, after) => before.session != after.session,
      listener: (_, state) {
        final session = state.session;
        if (session != null) onSession(session);
      },
      child: Scaffold(
        body: MouseRegion(
          onHover: (_) => context.read<ControlsCubit>().wake(),
          child: Stack(
            children: [
              Positioned.fill(
                child: VideoStage(
                  controller: widget.surface,
                  rotate: session.session?.rotate ?? 0,
                  opened: session.path != null,
                  onPick: pick,
                ),
              ),
              Positioned(
                top: inset,
                left: AppSize.layoutInset,
                right: panel.panelOpen
                    ? besidePanel
                    : inset + AppSize.controlButton + AppScale.s14,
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
                        label: context.l10n.settings,
                        onPressed: openSettings,
                        child: const Icon(
                          AppIcons.tune,
                          size: AppSize.controlIconSmall,
                        ),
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
                    const SizedBox(width: AppScale.s8),
                    GlassPanel(
                      radius: AppRadii.control,
                      child: CtlButton(
                        label: context.l10n.profileLabel(learner.name),
                        onPressed: switchProfile,
                        child: ProfileAvatar(profile: learner),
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
              if (session.resumeOffer case final offered?)
                Positioned(
                  left: AppSize.layoutInset,
                  top: AppScale.s100,
                  child: ResumePrompt(
                    at: offered,
                    onAnswer: (resume) =>
                        unawaited(playback.answerResume(resume)),
                  ),
                ),
              if (session.prewatch && session.path != null)
                Positioned.fill(
                  left: AppSize.layoutInset,
                  right: besidePanel,
                  child: Center(
                    child: SingleChildScrollView(
                      child: PreWatch(
                        analysis: analysis,
                        cues: sub.cues,
                        onAnswer: answerQuiz,
                        onStart: startWatching,
                        onSettings: openSettings,
                        speech: speech,
                        whisperModel: session.preferences.whisperModel,
                        onWhisperModel: playback.setWhisperModel,
                      ),
                    ),
                  ),
                ),
              if (session.error case final error? when !session.errorDismissed)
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
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppScale.s10),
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
                                label: Text(context.l10n.translateSelection),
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
                    if (!session.prewatch) // the pre-watch panel would sit on top of the lines
                      SubtitleOverlay(
                        player: widget.player,
                        selected: panel.selected.keys.toSet(),
                        onWord: onWord,
                      ),
                  ],
                ),
              ),
              Positioned(
                left: AppSize.layoutInset,
                right: besidePanel,
                bottom: AppSize.layoutInset,
                child: MouseRegion(
                  onEnter: (_) => context.read<ControlsCubit>().over(true),
                  onExit: (_) => context.read<ControlsCubit>().over(false),
                  child: AnimatedOpacity(
                    opacity: controls.visible ? 1 : 0,
                    duration: AppMotion.quick,
                    child: IgnorePointer(
                      ignoring: !controls.visible,
                      child: ControlBar(
                        player: widget.player,
                        loop: controls.loop,
                        fullscreen: controls.fullscreen,
                        onAbLoop: context.read<ControlsCubit>().cycleLoop,
                        onFrameStep: stepFrame,
                        onFullscreen: () => unawaited(
                          context.read<ControlsCubit>().toggleFullscreen(),
                        ),
                        sources: sub.sources,
                        source: sub.source,
                        onSource: selectSource,
                        onLoadFile: loadSubtitleFile,
                        onSpeech: speech == null || speech!.running
                            ? null
                            : () => speech!.start(),
                        nativeSource: sub.nativeSource,
                        onNative: selectNative,
                        blur: sub.blur,
                        onBlur: context.read<SubtitlesCubit>().toggleBlur,
                        onReplay: replayLine,
                        onReplaySlow: () => replayLine(slow: true),
                        onTranslateLine: translateLine,
                        markers: markers,
                        pauseOnUnknown: session.preferences.pauseOnUnknown,
                        onPauseOnUnknown: playback.togglePauseOnUnknown,
                      ),
                    ),
                  ),
                ),
              ),
              if (!panel.panelOpen)
                Positioned(
                  top: inset,
                  right: inset,
                  child: GlassPanel(
                    radius: AppRadii.control,
                    child: CtlButton(
                      label: context.l10n.showPanel,
                      onPressed: feed.togglePanel,
                      child: const Icon(AppIcons.back),
                    ),
                  ),
                ),
              if (panel.panelOpen)
                Positioned(
                  top: inset,
                  right: inset,
                  bottom: inset,
                  width: AppSize.panelWidth,
                  child: FeedPanel(actions: feedActions, onAsk: askQuestion),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
