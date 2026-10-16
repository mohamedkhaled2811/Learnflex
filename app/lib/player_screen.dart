/// The player screen: the video, the side panel and the controls.
///
/// It sits beside `main.dart` rather than in `core/` or a feature: the player
/// is the one screen that is not a feature yet, and the rest of its widgets
/// (`glass.dart`, `overlay.dart`, `prewatch.dart`, …) still live at `lib/`. The
/// route generator imports this file, not `main`, so the app shell no longer
/// depends on the player.
library;

import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/feed/presentation/widgets/feed_list.dart';
import 'package:learnflex/features/feed/presentation/widgets/feed_panel.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/profile_picker.dart';
import 'package:learnflex/features/profiles/presentation/widgets/profile_avatar.dart';
import 'package:learnflex/features/subtitles/data/subtitle_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/subtitle_labels.dart';
import 'package:learnflex/features/subtitles/presentation/widgets/subtitle_overlay.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:learnflex/features/word_cards/data/word_card_dto.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'analysis.dart';
import 'core/routing/routes.dart';
import 'core/sidecar/sidecar_client.dart';
import 'glass.dart';
import 'markers.dart';
import 'prewatch.dart';
import 'settings_screen.dart';
import 'speech.dart';

const videoExtensions = [
  'mkv',
  'mp4',
  'm4v',
  'mov',
  'avi',
  'webm',
  'ts',
  'm2ts',
  'mts',
  'flv',
  'wmv',
  'asf',
  'mpg',
  'mpeg',
  'vob',
  'ogv',
  '3gp',
];

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.sidecar,
    required this.vocabulary,
    this.initialPath,
    this.resume,
    this.prewatch = true,
  });

  final SidecarClient sidecar;
  final VocabularyRepository vocabulary;
  final String? initialPath;

  /// For [initialPath]: true to go on from its saved position, false to start
  /// over, null to ask.
  final bool? resume;

  /// For [initialPath]: false to skip the pre-watch screen and play at once.
  final bool prewatch;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  // hwdec=auto is media_kit's default; the app draws its own subtitles later.
  late final player = Player();
  late final controller = VideoController(player);
  String? path;
  bool fullscreen = false;
  // In fullscreen the control bar hides once the mouse rests, unless it rests on the bar.
  bool controlsShown = true;
  bool overControls = false;
  Timer? hideControls;
  (Duration?, Duration?) loop = (null, null);
  StreamSubscription<Duration>? slowReplay;
  String? mediaId;
  int rotate =
      0; // clockwise degrees from the file's rotation tag (phone videos)
  Duration? resumeAt; // saved position offered after opening, until answered
  late final Timer saver;
  late final StreamSubscription<bool> pauses;
  late final StreamSubscription<String> errors;
  // First libmpv error for the open file, with ffprobe's view of it. Shown once per file.
  String? playError;
  Map<String, dynamic>? probe;
  bool errorDismissed = false;
  Analysis?
  analysis; // the pre-watch analysis of the loaded target-language source
  bool prewatch = false; // the pre-watch screen is up (after a file opens, until Start watching)
  // Settings: pause when a line with an unknown word starts; speech-recognition model size.
  bool pauseOnUnknown = false;
  String whisperModel = 'small';
  Speech? speech; // speech-recognition subtitles for the open file
  int lastCue =
      -1; // the line playback was last in, to notice entering a new one
  late final StreamSubscription<Duration> cueWatch;
  // How the first file starts, as the library asked; register uses it once.
  late bool? startResume = widget.resume;

  NativePlayer get mpv => player.platform as NativePlayer;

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
    // The app turns rotated video itself (RotatedBox, angle from /media/open). libmpv
    // 0.34's CPU output path asserts on rotated frames and kills the app (phone MOVs on Linux).
    mpv.setProperty('video-rotate', 'no');
    Duration? lastPosition;
    saver = Timer.periodic(const Duration(seconds: 5), (_) {
      final s = player.state;
      if (!s.playing) return;
      savePosition();
      // Some damaged files (e.g. truncated) only make mpv warn, then sit at one spot forever.
      if (s.position == lastPosition && !s.buffering && !s.completed) {
        onPlayError(context.l10n.playbackStuck(clock(s.position)));
      }
      lastPosition = s.position;
    });
    pauses = player.stream.playing.listen((playing) {
      if (!playing) savePosition();
    });
    errors = player.stream.error.listen(onPlayError);
    cueWatch = player.stream.position.listen(onPosition);
    widget.sidecar
        .send('GET', '/settings')
        .then((s) {
          if (mounted) {
            setState(() {
              pauseOnUnknown = s['pause_on_unknown'] == true;
              whisperModel = s['whisper_model'] as String;
            });
          }
        })
        .catchError((Object e) => debugPrint('settings: $e'));
    if (widget.initialPath != null) {
      open(widget.initialPath!);
      if (!widget.prewatch) prewatch = false;
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(onKey);
    saver.cancel();
    pauses.cancel();
    errors.cancel();
    cueWatch.cancel();
    slowReplay?.cancel();
    hideControls?.cancel();
    analysis?.close();
    speech?.cancel();
    speech?.dispose();
    savePosition();
    player.dispose();
    super.dispose();
  }

  void open(String path) {
    savePosition();
    analysis?.close();
    speech?.cancel();
    speech?.dispose();
    player.open(Media(path), play: false); // the pre-watch screen comes first
    setLoop(null, null); // mpv keeps ab-loop across files
    sub.clear();
    feed.clear();
    setState(() {
      this.path = path;
      analysis = null;
      speech = null;
      prewatch = true;
      lastCue = -1;
      mediaId = null;
      rotate = 0;
      resumeAt = null;
      playError = null;
      probe = null;
      errorDismissed = false;
    });
    register(path);
  }

  /// Tells the sidecar about the file and offers its saved position. Playback never waits for this.
  Future<void> register(String path) async {
    final learner = context.read<ProfilesCubit>().state.active;
    final start = startResume;
    startResume = null;
    try {
      final sidecar = widget.sidecar;
      final media = await sidecar.send('POST', '/media/open', {'path': path});
      if (!mounted || this.path != path) return;
      final saved = Duration(milliseconds: media['last_position_ms'] as int);
      setState(() {
        mediaId = media['media_id'] as String;
        speech = Speech(sidecar, mediaId!, context.l10n, onSpeechDone)
          ..addListener(onSpeechProgress);
        if (saved > const Duration(seconds: 5) && start == null) {
          resumeAt = saved;
        }
        rotate = media['rotate'] as int;
      });
      if (start == true && saved > const Duration(seconds: 5)) {
        await seekWhenLoaded(saved);
      }
      if (start != null && !prewatch && mounted) player.play();
      final sources = [
        for (final j in media['subtitle_sources'] as List? ?? const [])
          SubtitleSourceDto.fromJson(j as Map<String, dynamic>).toDomain(),
      ];
      unawaited(
        followAnalysis(
          sub.sourcesLoaded(
            sources,
            offset: Duration(milliseconds: media['subtitle_offset_ms'] as int),
            targetLang: learner.targetLang,
            nativeLang: learner.nativeLang,
            mediaId: mediaId,
          ),
        ),
      );
    } catch (e) {
      debugPrint('media/open failed: $e');
    }
  }

  /// Seeks once the file is loaded: a seek before that is lost.
  Future<void> seekWhenLoaded(Duration to) async {
    if (player.state.duration == Duration.zero) {
      await player.stream.duration.firstWhere((d) => d > Duration.zero);
    }
    await player.seek(to);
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
      if (!prewatch && a.status != 'done') a.translate();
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
  void onPosition(Duration p) {
    final cues = sub.state.cues;
    final t = p - sub.state.offset;
    final i = lastStarted(cues, t);
    if (i == lastCue) return;
    lastCue = i;
    if (i >= 0 && !prewatch && t < cues[i].end) reachLine(cues[i]);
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
    if (pauseOnUnknown && player.state.playing) player.pause();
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

  void setWhisperModel(String size) {
    setState(() => whisperModel = size);
    _reportSidecarFailure(
      widget.sidecar.send('PUT', '/settings', {'whisper_model': size}),
      'save setting failed',
    );
  }

  void togglePauseOnUnknown() {
    setState(() => pauseOnUnknown = !pauseOnUnknown);
    _reportSidecarFailure(
      widget.sidecar.send('PUT', '/settings', {
        'pause_on_unknown': pauseOnUnknown,
      }),
      'save setting failed',
    );
  }

  void _reportSidecarFailure(
    Future<Map<String, dynamic>> request,
    String action,
  ) {
    unawaited(
      request.then<void>(
        (_) {},
        onError: (Object error) => debugPrint('$action: $error'),
      ),
    );
  }

  void replayCue(Cue cue) {
    player.seek(cue.start + sub.state.offset);
    player.play();
  }

  /// Answer a quiz card: true for "I know this", false for "I don't".
  void answerQuiz(WordCard card, bool known) =>
      analysis?.setStatus(card.lemma, known ? 'known' : 'unknown');

  /// Start watching or Skip quiz: either way the quiz is over, so the words marked unknown
  /// get translated and nothing else.
  void startWatching() {
    analysis?.translate();
    setState(() => prewatch = false);
    player.play();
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

  Future<void> onPlayError(String text) async {
    final path = this.path;
    if (path == null || playError != null || errorDismissed) return;
    setState(() => playError = text);
    try {
      final sidecar = widget.sidecar;
      final info = await sidecar.send('POST', '/media/probe', {'path': path});
      if (mounted && this.path == path) setState(() => probe = info);
    } catch (e) {
      if (mounted && this.path == path) setState(() => probe = {'error': '$e'});
    }
  }

  /// Saves where playback is; done when the returned future completes.
  Future<void> savePosition() async {
    final id = mediaId;
    final s = player.state;
    // Not before the user answered the resume offer, or we'd overwrite the saved spot.
    if (id == null || resumeAt != null || s.duration == Duration.zero) return;
    final finished = s.duration - s.position < const Duration(seconds: 10);
    final ms = finished ? 0 : s.position.inMilliseconds;
    try {
      await widget.sidecar.send('PUT', '/media/$id/position', {
        'position_ms': ms,
        'finished': finished,
      });
    } catch (error) {
      debugPrint('save position failed: $error');
    }
  }

  /// Back to the library once the position is saved, so the library shows it.
  Future<void> backToLibrary() async {
    player.pause();
    await savePosition();
    if (mounted) await Navigator.of(context).maybePop();
  }

  void answerResume(bool resume) {
    if (resume) player.seek(resumeAt!);
    setState(() => resumeAt = null);
  }

  Future<void> toggleFullscreen() async {
    await (fullscreen
        ? defaultExitNativeFullscreen()
        : defaultEnterNativeFullscreen());
    setState(() => fullscreen = !fullscreen);
    wakeControls();
  }

  /// The mouse moved: show the control bar and, in fullscreen, hide it again in 3 s.
  void wakeControls() {
    hideControls?.cancel();
    if (!controlsShown) setState(() => controlsShown = true);
    if (!fullscreen) return;
    hideControls = Timer(const Duration(seconds: 3), () {
      if (mounted && fullscreen && !overControls) {
        setState(() => controlsShown = false);
      }
    });
  }

  void stepFrame() => mpv.command(['frame-step']);

  /// First press sets A, second sets B, third clears (same as mpv's `l`).
  void cycleLoop() {
    final pos = player.state.position;
    final (a, b) = loop;
    if (a == null) {
      setLoop(pos, null);
    } else if (b == null) {
      pos < a ? setLoop(pos, a) : setLoop(a, pos);
    } else {
      setLoop(null, null);
    }
  }

  /// [ and ]: move the cues by so many milliseconds — the delta, not the total.
  void shiftSubtitles(int ms) =>
      unawaited(sub.shiftOffset(ms, mediaId: mediaId));

  /// R / S: back to the start of the line being heard (or the last one), optionally at 0.75×.
  void replayLine({bool slow = false}) {
    final cues = sub.state.cues;
    final offset = sub.state.offset;
    final i = lastStarted(cues, player.state.position - offset);
    if (i < 0) return;
    final cue = cues[i];
    slowReplay?.cancel();
    if (slow) {
      final rate = player.state.rate == .75 ? 1.0 : player.state.rate;
      player.setRate(.75);
      slowReplay = player.stream.position.listen((p) {
        if (p >= cue.end + offset) {
          player.setRate(rate);
          slowReplay?.cancel();
        }
      });
    }
    player.seek(cue.start + offset);
    player.play();
  }

  Future<void> openSettings() async {
    player.pause();
    try {
      if (mounted) await showProviderSettings(context, widget.sidecar);
    } catch (e) {
      debugPrint('settings: $e');
    }
  }

  Future<void> openVocabulary() async {
    player.pause();
    await Navigator.of(context).pushNamed(Routes.vocabulary);
  }

  /// Another learner: the open file starts over for them (new deck, cards and languages).
  Future<void> switchProfile() async {
    player.pause();
    final profiles = context.read<ProfilesCubit>();
    final before = profiles.state.activeId;
    final picked = await showProfilePicker(context);
    if (picked == null || picked.id == before || !mounted) return;
    feed.forgetCards(); // cards are written for a learner's languages and level
    final path = this.path;
    if (path != null) {
      open(path);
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
    player.pause(); // ponytail: always pauses; a "pause on click" switch can join settings later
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
      card: WordCardDto.fromDomain(card).toJson(),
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
    final i = lastStarted(cues, player.state.position - sub.state.offset);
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
    player.pause();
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
    player.pause();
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
      position: player.state.position - sub.state.offset, // cue time, as on screen
      question: question,
      about: about,
    );
  }

  void setLoop(Duration? a, Duration? b) {
    String secs(Duration? d) => d == null ? 'no' : '${d.inMicroseconds / 1e6}';
    mpv.setProperty('ab-loop-a', secs(a));
    mpv.setProperty('ab-loop-b', secs(b));
    setState(() => loop = (a, b));
  }

  void seekBy(Duration d) {
    final to = player.state.position + d;
    player.seek(to < Duration.zero ? Duration.zero : to);
  }

  /// A: pause, open the panel, put the caret in the ask box.
  void ask() {
    player.pause();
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
    if (prewatch) {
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
      LogicalKeyboardKey.arrowLeft => () => seekBy(const Duration(seconds: -5)),
      LogicalKeyboardKey.arrowRight => () => seekBy(const Duration(seconds: 5)),
      LogicalKeyboardKey.bracketLeft => () => shiftSubtitles(-100),
      LogicalKeyboardKey.bracketRight => () => shiftSubtitles(100),
      _ when repeat => null,
      LogicalKeyboardKey.space => player.playOrPause,
      LogicalKeyboardKey.keyA => ask,
      LogicalKeyboardKey.keyT => feed.togglePanel,
      LogicalKeyboardKey.keyF => toggleFullscreen,
      LogicalKeyboardKey.keyR => replayLine,
      LogicalKeyboardKey.keyC => translateLine,
      LogicalKeyboardKey.keyS => () => replayLine(slow: true),
      LogicalKeyboardKey.keyB => sub.toggleBlur,
      LogicalKeyboardKey.keyL => sub.toggleNativeLine,
      LogicalKeyboardKey.escape when fullscreen => toggleFullscreen,
      _ => null,
    };
    action?.call();
    return action != null;
  }

  Future<void> pick() async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: context.l10n.videoFiles, extensions: videoExtensions),
        XTypeGroup(label: context.l10n.allFiles),
      ],
    );
    if (file != null) open(file.path);
  }

  @override
  Widget build(BuildContext context) {
    final learner = context.watch<ProfilesCubit>().state.active;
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
    return Scaffold(
      body: MouseRegion(
        onHover: (_) => wakeControls(),
        child: Stack(
          children: [
            Positioned.fill(
              child: path != null
                  ? RotatedBox(
                      quarterTurns: rotate ~/ 90,
                      child: Video(
                        controller: controller,
                        controls: NoVideoControls,
                        // The app draws its own clickable subtitles (P1-8).
                        subtitleViewConfiguration:
                            const SubtitleViewConfiguration(visible: false),
                      ),
                    )
                  : Center(
                      child: FilledButton(
                        onPressed: pick,
                        child: Text(context.l10n.openVideo),
                      ),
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
                          path?.split(RegExp(r'[/\\]')).last ??
                              context.l10n.noFileOpen,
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
            if (resumeAt != null)
              Positioned(
                left: AppSize.layoutInset,
                top: AppScale.s100,
                child: GlassPanel(
                  radius: AppRadii.control,
                  padding: const EdgeInsets.fromLTRB(
                    AppScale.s18,
                    AppScale.s4,
                    AppScale.s4,
                    AppScale.s4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.l10n.resumeQuestion(clock(resumeAt!))),
                      const SizedBox(width: AppScale.s8),
                      TextButton(
                        onPressed: () => answerResume(true),
                        child: Text(context.l10n.resume),
                      ),
                      CtlButton(
                        label: context.l10n.startOver,
                        onPressed: () => answerResume(false),
                        child: const Icon(AppIcons.close, size: AppScale.s18),
                      ),
                    ],
                  ),
                ),
              ),
            if (prewatch && path != null)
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
                      whisperModel: whisperModel,
                      onWhisperModel: setWhisperModel,
                    ),
                  ),
                ),
              ),
            if (playError != null && !errorDismissed)
              Positioned.fill(
                right: besidePanel,
                child: Center(
                  child: PlaybackError(
                    message: playError!,
                    probe: probe,
                    onOpenOther: pick,
                    onDismiss: () => setState(() => errorDismissed = true),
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
                  if (!prewatch) // the pre-watch panel would sit on top of the lines
                    SubtitleOverlay(
                      player: player,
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
                onEnter: (_) => overControls = true,
                onExit: (_) {
                  overControls = false;
                  wakeControls();
                },
                child: AnimatedOpacity(
                  opacity: controlsShown ? 1 : 0,
                  duration: AppMotion.quick,
                  child: IgnorePointer(
                    ignoring: !controlsShown,
                    child: ControlBar(
                      player: player,
                      loop: loop,
                      fullscreen: fullscreen,
                      onAbLoop: cycleLoop,
                      onFrameStep: stepFrame,
                      onFullscreen: toggleFullscreen,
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
                      pauseOnUnknown: pauseOnUnknown,
                      onPauseOnUnknown: togglePauseOnUnknown,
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
    );
  }
}

/// libmpv's error plus what ffprobe can tell about the file (container, codecs, sizes).
class PlaybackError extends StatelessWidget {
  const PlaybackError({
    super.key,
    required this.message,
    required this.probe,
    required this.onOpenOther,
    required this.onDismiss,
  });

  final String message;
  final Map<String, dynamic>? probe;
  final VoidCallback onOpenOther;
  final VoidCallback onDismiss;

  /// An ffprobe error can be long; show four lines and ellipsis the rest.
  static const _errorMaxLines = 4;

  static String _stream(AppLocalizations l10n, Map<String, dynamic> s) {
    final w = s['width'], h = s['height'], ch = s['channels'];
    return [
      '#${s['index']} ${s['type']}',
      [s['codec'], if (s['profile'] != null) '(${s['profile']})'].join(' '),
      if (w != null && h != null) '$w×$h',
      s['pix_fmt'],
      if (ch != null) l10n.channelsShort(ch),
      s['language'],
    ].whereType<String>().join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    const muted = AppTextStyles.muted;
    final p = probe;
    final streams = (p?['streams'] as List?)?.cast<Map<String, dynamic>>();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
      child: GlassPanel(
        padding: const EdgeInsets.all(AppScale.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.cantPlayFile,
              style: AppTextStyles.semiBold(size: AppFontSize.s20),
            ),
            const SizedBox(height: AppScale.s6),
            Text(message, style: muted),
            const SizedBox(height: AppScale.s16),
            if (p == null)
              Text(context.l10n.readingFile, style: muted)
            else ...[
              if (p['container'] != null)
                Text(context.l10n.containerLabel(p['container'])),
              for (final s in streams ?? const [])
                Text(_stream(context.l10n, s)),
              if (p['error'] != null) ...[
                const SizedBox(height: AppScale.s8),
                Text(
                  context.l10n.ffprobeLabel(p['error']),
                  style: muted,
                  maxLines: _errorMaxLines,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
            const SizedBox(height: AppScale.s20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: onDismiss,
                  child: Text(context.l10n.keepWatching),
                ),
                const SizedBox(width: AppScale.s8),
                FilledButton(
                  onPressed: onOpenOther,
                  child: Text(context.l10n.openAnotherFile),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Phase 0 check that sidecar progress events reach the UI. Goes away with the real jobs.
class DemoJob extends StatefulWidget {
  const DemoJob({super.key, required this.sidecar});

  final SidecarClient sidecar;

  @override
  State<DemoJob> createState() => _DemoJobState();
}

class _DemoJobState extends State<DemoJob> {
  double? progress;
  String? error;

  Future<void> run() async {
    setState(() {
      progress = 0;
      error = null;
    });
    try {
      await for (final e in widget.sidecar.events('/demo/progress')) {
        setState(() => progress = (e['progress'] as num).toDouble());
      }
    } catch (e) {
      setState(() => error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final running = progress != null && progress! < 1 && error == null;
    return Container(
      padding: const EdgeInsets.all(AppScale.s16),
      decoration: BoxDecoration(
        color: ColorManager.fill,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            onPressed: running ? null : run,
            style: OutlinedButton.styleFrom(
              foregroundColor: ColorManager.text,
              side: AppBorders.quiet,
            ),
            child: Text(context.l10n.runDemoJob),
          ),
          if (progress != null) ...[
            const SizedBox(height: AppScale.s8),
            LinearProgressIndicator(value: progress),
            Text('${(progress! * 100).round()}%', textAlign: TextAlign.end),
          ],
          if (error != null) Text(error!, style: AppTextStyles.error),
        ],
      ),
    );
  }
}
