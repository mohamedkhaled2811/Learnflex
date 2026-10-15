import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/app_lifecycle.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/theme_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/title_bar.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/library_screen.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_state.dart';
import 'package:learnflex/features/profiles/presentation/profile_picker.dart';
import 'package:learnflex/features/profiles/presentation/widgets/profile_avatar.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_state.dart';
import 'package:learnflex/features/vocabulary/domain/repositories/vocabulary_repository.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'analysis.dart';
import 'card_view.dart';
import 'core/routing/routes.dart';
import 'core/sidecar/sidecar_client.dart';
import 'feed.dart';
import 'glass.dart';
import 'markers.dart';
import 'overlay.dart';
import 'prewatch.dart';
import 'routes_manager.dart';
import 'settings_screen.dart';
import 'speech.dart';
import 'subtitles.dart';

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

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await hideSystemTitleBar();

  await configureDependencies();
  // The saved interface language, before the first frame, so it never flashes
  // the wrong way round. A sidecar that will not answer leaves English standing.
  await sl<InterfaceLanguageCubit>().load();

  runApp(
    MultiBlocProvider(
      // Above MaterialApp, so every route and dialog shares the profiles and the
      // interface language. The language cubit is the locator's singleton, so
      // the app draws what `main` already loaded.
      providers: [
        BlocProvider(create: (_) => sl<ProfilesCubit>()..load()),
        BlocProvider.value(value: sl<InterfaceLanguageCubit>()),
      ],
      child: LearnflexApp(initialPath: args.isEmpty ? null : args.first),
    ),
  );
}

class LearnflexApp extends StatefulWidget {
  const LearnflexApp({super.key, this.initialPath});

  /// A video given on the command line, played at once.
  final String? initialPath;

  @override
  State<LearnflexApp> createState() => _LearnflexAppState();
}

class _LearnflexAppState extends State<LearnflexApp> {
  /// Whether the launch picker has been answered. The picker is skipped when
  /// there is only one profile.
  bool picked = false;

  @override
  void dispose() {
    unawaited(
      appShutdown().catchError((Object error) {
        debugPrint('App shutdown failed: $error');
      }),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ProfilesCubit, ProfilesState>(
        builder: (context, state) {
          final Widget home;
          if (state.loading) {
            home = const _Splash();
          } else if (!picked && state.all.length > 1) {
            home = Scaffold(
              body: Backdrop(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSize.inset),
                    child: ProfilePicker(
                      onPicked: (_) => setState(() => picked = true),
                    ),
                  ),
                ),
              ),
            );
          } else {
            home = BlocProvider(
              create: (_) => sl<LibraryCubit>(),
              child: LibraryScreen(initialVideo: widget.initialPath),
            );
          }
          // One choice redraws every line: the cubit picks the locale, and this
          // rebuild turns it into new text and a new direction.
          return BlocBuilder<InterfaceLanguageCubit, InterfaceLanguageState>(
            builder: (context, language) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: cinemaGlassTheme(),
              locale: Locale(language.language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: home,
              builder: hasCustomTitleBar
                  ? (context, child) => Column(
                      children: [
                        const TitleBar(),
                        Expanded(child: child!),
                      ],
                    )
                  : null,
              onGenerateRoute: RouteGenerator.onGenerateRoute,
            ),
          );
        },
      );
}

/// Shown while the profiles are still loading.
class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Backdrop(child: Center(child: CircularProgressIndicator())),
  );
}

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
  int tab = 0;
  bool fullscreen = false;
  // In fullscreen the control bar hides once the mouse rests, unless it rests on the bar.
  bool controlsShown = true;
  bool overControls = false;
  Timer? hideControls;
  bool panelOpen = true;
  (Duration?, Duration?) loop = (null, null);
  List<SubSource> sources = [];
  SubSource? source;
  List<Cue> cues = [];
  String? subtitleStatus; // "Loading subtitles…", a count, or why it failed
  SubSource? nativeSource; // optional second line in the native language
  List<Cue> nativeCues = [];
  bool showNative = true;
  bool blur = false;
  Duration offset = Duration.zero;
  int? sourceId; // the loaded subtitle source; cards refer to its lines
  final feed = <FeedItem>[];
  final feedScroll = ScrollController();
  final askText = TextEditingController();
  String?
  askAbout; // what the next question is about (selected words or a card)
  bool chatting = false;
  // Shift+click picks words for "Ask about this", keyed like the overlay's wordKey.
  final selectedWords =
      <String, ({Cue cue, int line, int token, String word})>{};
  final cardCache = <String, Map<String, dynamic>>{}; // '$sourceId:$cue:$word'
  StreamSubscription<Duration>? slowReplay;
  final askFocus = FocusNode();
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
  final postedCards =
      <int>{}; // analysis cards already in the feed as full cards
  final postedOccurrences = <String>{}; // '$cardId:$cueIndex' already posted
  late final StreamSubscription<Duration> cueWatch;
  // How the first file starts, as the library asked; register uses it once.
  late bool? startResume = widget.resume;

  NativePlayer get mpv => player.platform as NativePlayer;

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
    askFocus.dispose();
    feedScroll.dispose();
    askText.dispose();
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
    setState(() {
      this.path = path;
      analysis = null;
      speech = null;
      prewatch = true;
      lastCue = -1;
      postedCards.clear();
      postedOccurrences.clear();
      sources = [];
      source = null;
      cues = [];
      subtitleStatus = null;
      nativeSource = null;
      nativeCues = [];
      offset = Duration.zero;
      sourceId = null;
      feed.clear();
      askAbout = null;
      selectedWords.clear();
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
        sources = (media['subtitle_sources'] as List).cast<SubSource>();
        offset = Duration(milliseconds: media['subtitle_offset_ms'] as int);
        rotate = media['rotate'] as int;
      });
      if (start == true && saved > const Duration(seconds: 5)) {
        await seekWhenLoaded(saved);
      }
      if (start != null && !prewatch && mounted) player.play();
      final pick = defaultSource(sources, learner.targetLang);
      if (pick != null) selectSource(pick);
      final second = defaultSource(
        sources.where((x) => !sameSource(x, pick)).toList(),
        learner.nativeLang,
        untaggedCounts: false,
      );
      if (second != null) selectNative(second);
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

  Future<(int, List<Cue>)> fetchCues(SubSource s) async {
    final sidecar = widget.sidecar;
    final res = await sidecar.send('POST', '/subtitles/load', {
      'media_id': mediaId,
      for (final k in ['kind', 'locator', 'codec', 'lang']) k: s[k],
    });
    return (
      res['source_id'] as int,
      [for (final c in res['cues'] as List) Cue.fromJson(c)],
    );
  }

  Future<void> selectNative(SubSource? s) async {
    final path = this.path;
    setState(() {
      nativeSource = s;
      nativeCues = [];
    });
    if (s == null || mediaId == null) return;
    try {
      final (_, loaded) = await fetchCues(s);
      if (mounted && this.path == path && sameSource(nativeSource, s)) {
        setState(() => nativeCues = loaded);
      }
    } catch (e) {
      debugPrint('native subtitles failed: $e');
    }
  }

  Future<void> selectSource(SubSource? s) async {
    final path = this.path;
    analysis?.close();
    setState(() {
      analysis = null;
      source = s;
      cues = [];
      subtitleStatus = s == null ? null : context.l10n.loadingSubtitles;
    });
    if (s == null || mediaId == null) return;
    try {
      final (id, loaded) = await fetchCues(s);
      if (!mounted || this.path != path || !sameSource(source, s)) return;
      setState(() {
        sourceId = id;
        cues = loaded;
        subtitleStatus = loaded.isEmpty
            ? context.l10n.noSubtitleLines
            : context.l10n.subtitleLines(loaded.length);
      });
      if (loaded.isNotEmpty) startAnalysis(id);
    } catch (e) {
      if (mounted && this.path == path && sameSource(source, s)) {
        setState(() => subtitleStatus = context.l10n.couldntLoadSubtitles(e));
      }
    }
  }

  Future<void> startAnalysis(int sourceId) async {
    final a = Analysis(widget.sidecar, sourceId);
    if (!mounted || this.sourceId != sourceId) return a.close();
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
    return [
      for (final c in a.shown)
        for (final o in c['occurrences'] as List)
          (
            at: Duration(milliseconds: o['start_ms'] as int) + offset,
            term: c['term'] as String,
            expression: c['type'] != 'word',
          ),
    ];
  }

  /// Notices playback entering a line and posts the cards of its unknown words.
  void onPosition(Duration p) {
    final t = p - offset;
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
    final here = [
      for (final c in a.shown)
        if ((c['occurrences'] as List).any((o) => o['cue_idx'] == cue.index)) c,
    ];
    if (here.isEmpty) return;
    if (pauseOnUnknown && player.state.playing) player.pause();
    final fresh = here
        .where((c) => postedOccurrences.add('${c['id']}:${cue.index}'))
        .toList();
    if (fresh.isEmpty) return;
    changeFeed(() {
      for (final c in fresh) {
        feed.add(
          postedCards.add(c['id'] as int)
              ? CardItem(cue, c['term'] as String, card: c)
              : SeenItem(cue, c['term'] as String),
        );
      }
    });
  }

  /// New speech-recognition subtitles: list them and load them (which starts the analysis).
  void onSpeechDone(SubSource s) {
    if (!sources.any((x) => sameSource(x, s))) {
      setState(() => sources = [...sources, s]);
    }
    selectSource(s);
  }

  void onSpeechProgress() {
    final s = speech;
    if (!mounted || s == null) return;
    setState(() {
      if (s.running) subtitleStatus = s.label;
      final error = s.error;
      if (error != null) subtitleStatus = context.l10n.speechError(error);
    });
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
    player.seek(cue.start + offset);
    player.play();
  }

  void answerQuiz(Map<String, dynamic> card, bool known) =>
      analysis?.setStatus(card['lemma'] as String, known ? 'known' : 'unknown');

  /// Start watching or Skip quiz: either way the quiz is over, so the words marked unknown
  /// get translated and nothing else.
  void startWatching() {
    analysis?.translate();
    setState(() => prewatch = false);
    player.play();
  }

  Future<void> loadSubtitleFile() async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: context.l10n.subtitles,
          extensions: const ['srt', 'vtt', 'ass', 'ssa', 'sub'],
        ),
        XTypeGroup(label: context.l10n.allFiles),
      ],
    );
    if (file == null) return;
    final s = <String, dynamic>{
      'kind': 'external',
      'locator': file.path,
      'lang': null,
      'codec': file.name.split('.').last.toLowerCase(),
      'title': file.name,
      'image': false,
    };
    if (!sources.any((x) => sameSource(x, s))) {
      setState(() => sources = [...sources, s]);
    }
    selectSource(s);
  }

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

  void shiftSubtitles(int ms) {
    setState(() {
      offset += Duration(milliseconds: ms);
      final v = offset.inMilliseconds;
      subtitleStatus = context.l10n.subtitleOffset('${v > 0 ? '+' : ''}$v');
    });
    final id = mediaId;
    if (id == null) return;
    _reportSidecarFailure(
      widget.sidecar.send('PUT', '/media/$id/offset', {
        'offset_ms': offset.inMilliseconds,
      }),
      'save offset failed',
    );
  }

  /// R / S: back to the start of the line being heard (or the last one), optionally at 0.75×.
  void replayLine({bool slow = false}) {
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
    cardCache.clear(); // cards are written for a learner's languages and level
    final path = this.path;
    if (path != null) {
      open(path);
    } else {
      setState(() {});
    }
  }

  /// Changes the feed and keeps it scrolled to the end, unless the reader scrolled up.
  void changeFeed(VoidCallback change) {
    final stick =
        !feedScroll.hasClients ||
        feedScroll.position.pixels >= feedScroll.position.maxScrollExtent - 40;
    setState(change);
    if (stick) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (feedScroll.hasClients) {
          feedScroll.jumpTo(feedScroll.position.maxScrollExtent);
        }
      });
    }
  }

  /// Click: post the word's card (made on demand, cached per line and word).
  /// Shift+click: add the word to or remove it from the "Ask about this" selection.
  Future<void> onWord(Cue cue, String word, int line, int token) async {
    if (HardwareKeyboard.instance.isShiftPressed) {
      final key = wordKey(cue, line, token);
      setState(() {
        if (selectedWords.remove(key) == null) {
          selectedWords[key] = (cue: cue, line: line, token: token, word: word);
        }
      });
      return;
    }
    postCard(cue, word);
  }

  /// Posts the card for [term] as used in [cue]: a word, picked words or a whole line.
  void postCard(Cue cue, String term) {
    player.pause(); // ponytail: always pauses; a "pause on click" switch can join settings later
    final id = sourceId;
    final key = '$id:${cue.index}:${term.toLowerCase()}';
    final item = CardItem(cue, term, card: cardCache[key]);
    changeFeed(() {
      feed.add(item);
      panelOpen = true;
    });
    if (item.card == null && id != null) loadCard(item, id, key);
  }

  Future<void> loadCard(CardItem item, int id, String key) async {
    setState(() => item.error = null);
    try {
      final card = await widget.sidecar.send('POST', '/cards/single', {
        'source_id': id,
        'cue_index': item.cue.index,
        'term': item.word,
      });
      cardCache[key] = card;
      if (mounted) changeFeed(() => item.card = card);
    } catch (e) {
      if (mounted) setState(() => item.error = '$e');
    }
  }

  /// Save: the card and its line go into the vocabulary (the sidecar copies them).
  /// The flag goes on the card itself, which deck cards and the card cache share,
  /// so every place showing this card says Saved; the sidecar sends it on cards too.
  Future<void> saveCard(CardItem item) async {
    final id = sourceId, card = item.card;
    if (id == null || card == null) return;
    setState(() => card['saved'] = true);
    try {
      await widget.vocabulary.saveCard(
        sourceId: id,
        cueIndex: item.cue.index,
        card: card,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => card['saved'] = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.couldntSaveWord(item.word, messageFor(e))),
        ),
      );
    }
  }

  /// The shift+clicked words in reading order.
  List<({Cue cue, int line, int token, String word})> get pickedWords =>
      selectedWords.values.toList()..sort(
        (a, b) => a.cue.index != b.cue.index
            ? a.cue.index - b.cue.index
            : a.line != b.line
            ? a.line - b.line
            : a.token - b.token,
      );

  /// One card for the picked words together, read in the line of the first.
  void translateSelection() {
    final words = pickedWords;
    setState(selectedWords.clear);
    postCard(words.first.cue, words.map((w) => w.word).join(' '));
  }

  /// C: one card for the whole line being heard (or the last one).
  void translateLine() {
    final i = lastStarted(cues, player.state.position - offset);
    if (i >= 0) postCard(cues[i], cues[i].text.replaceAll('\n', ' '));
  }

  void askAboutSelection() {
    final words = pickedWords;
    final line = words.first.cue.text.replaceAll('\n', ' ');
    setState(() {
      askAbout = context.l10n.wordInLine(
        words.map((w) => w.word).join(' '),
        line,
      );
      selectedWords.clear();
    });
    ask();
  }

  Future<void> sendQuestion() async {
    final question = askText.text.trim();
    final id = mediaId;
    if (question.isEmpty || chatting) return;
    player.pause();
    final about = askAbout;
    final answer = ChatItem('assistant', '', streaming: true);
    changeFeed(() {
      feed.add(
        ChatItem('user', about == null ? question : '$question\n($about)'),
      );
      feed.add(answer);
      askText.clear();
      askAbout = null;
      chatting = true;
    });
    try {
      if (id == null) {
        throw StateError(context.l10n.stillReading);
      }
      final sidecar = widget.sidecar;
      final position = player.state.position - offset; // cue time, as on screen
      await for (final e in sidecar.events(
        '/chat',
        body: {
          'media_id': id,
          'source_id': sourceId,
          'position_ms': position.isNegative ? 0 : position.inMilliseconds,
          'question': question,
          'selection': about,
        },
      )) {
        if (!mounted) return;
        changeFeed(() {
          if (e['delta'] case final String piece) answer.text += piece;
          if (e['error'] case final String error) answer.error = error;
        });
      }
    } catch (e) {
      answer.error = '$e';
    } finally {
      if (mounted) {
        setState(() {
          answer.streaming = false;
          chatting = false;
        });
      }
    }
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

  void togglePanel() => setState(() => panelOpen = !panelOpen);

  void ask() {
    player.pause();
    setState(() => panelOpen = true);
    // The box only exists after the next build if the panel was hidden.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => askFocus.requestFocus(),
    );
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
      LogicalKeyboardKey.keyT => togglePanel,
      LogicalKeyboardKey.keyF => toggleFullscreen,
      LogicalKeyboardKey.keyR => replayLine,
      LogicalKeyboardKey.keyC => translateLine,
      LogicalKeyboardKey.keyS => () => replayLine(slow: true),
      LogicalKeyboardKey.keyB => () => setState(() => blur = !blur),
      LogicalKeyboardKey.keyL => () => setState(() => showNative = !showNative),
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
    const inset = AppSize.inset;
    // The control bar stops short of the panel so the panel's column stays clear.
    final besidePanel = panelOpen
        ? AppSize.panelWidth + inset + AppSize.controlButton
        : AppSize.layoutInset;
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
              right: panelOpen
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
                        if (subtitleStatus != null)
                          Text(
                            subtitleStatus!,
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
                        child: const Icon(
                          AppIcons.close,
                          size: AppScale.s18,
                        ),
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
                      cues: cues,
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
                  if (selectedWords.isNotEmpty)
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
                              onPressed: () => setState(selectedWords.clear),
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
                      cues: cues,
                      native: showNative ? nativeCues : const [],
                      nativeRtl: Languages.isRtl(learner.nativeLang),
                      offset: offset,
                      blur: blur,
                      selected: selectedWords.keys.toSet(),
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
                      sources: sources,
                      source: source,
                      onSource: selectSource,
                      onLoadFile: loadSubtitleFile,
                      onSpeech: speech == null || speech!.running
                          ? null
                          : () => speech!.start(),
                      nativeSource: nativeSource,
                      onNative: selectNative,
                      blur: blur,
                      onBlur: () => setState(() => blur = !blur),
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
            if (!panelOpen)
              Positioned(
                top: inset,
                right: inset,
                child: GlassPanel(
                  radius: AppRadii.control,
                  child: CtlButton(
                    label: context.l10n.showPanel,
                    onPressed: togglePanel,
                    child: const Icon(AppIcons.back),
                  ),
                ),
              ),
            if (panelOpen)
              Positioned(
                top: inset,
                right: inset,
                bottom: inset,
                width: AppSize.panelWidth,
                child: GlassPanel(
                  padding: const EdgeInsets.all(AppScale.s16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          PillTabs(
                            labels: [
                              context.l10n.panelFeed,
                              context.l10n.panelCards,
                              context.l10n.panelChat,
                            ],
                            selected: tab,
                            onChanged: (i) => setState(() => tab = i),
                          ),
                          const Spacer(),
                          CtlButton(
                            label: context.l10n.hidePanel,
                            onPressed: togglePanel,
                            child: const Icon(AppIcons.forward),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppScale.s14),
                      Expanded(
                        child: feed.isEmpty
                            ? ListView(
                                children: [
                                  Text(
                                    context.l10n.selectHint,
                                    style: AppTextStyles.muted,
                                  ),
                                ],
                              )
                            : ListView(
                                controller: feedScroll,
                                children: [
                                  for (final item in feed)
                                    if (tab == 0 ||
                                        (tab == 1) == (item is! ChatItem))
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: AppScale.s12,
                                        ),
                                        child: switch (item) {
                                          CardItem() => WordCard(
                                            cue: item.cue,
                                            word: item.word,
                                            card: item.card,
                                            error: item.error,
                                            nativeRtl: Languages.isRtl(
                                              learner.nativeLang,
                                            ),
                                            onReplay: () => replayCue(item.cue),
                                            onKnown:
                                                item.card?['lemma'] is String
                                                ? () => analysis?.setStatus(
                                                    item.card!['lemma']
                                                        as String,
                                                    'known',
                                                  )
                                                : null,
                                            onSave: item.card == null
                                                ? null
                                                : () => saveCard(item),
                                            saved: item.card?['saved'] == true,
                                            onRetry: () => loadCard(
                                              item,
                                              sourceId!,
                                              '$sourceId:${item.cue.index}:${item.word.toLowerCase()}',
                                            ),
                                            onAskMore: () {
                                              setState(
                                                () => askAbout = context.l10n
                                                    .wordInLine(
                                                      item.card?['term'] ??
                                                          item.word,
                                                      item.cue.text.replaceAll(
                                                        '\n',
                                                        ' ',
                                                      ),
                                                    ),
                                              );
                                              ask();
                                            },
                                          ),
                                          SeenItem() => SeenChip(
                                            item: item,
                                            onReplay: () => replayCue(item.cue),
                                          ),
                                          ChatItem() => ChatBubble(item: item),
                                        },
                                      ),
                                ],
                              ),
                      ),
                      const SizedBox(height: AppScale.s14),
                      AskBox(
                        controller: askText,
                        focusNode: askFocus,
                        about: askAbout,
                        busy: chatting,
                        onSend: sendQuestion,
                        onClearAbout: () => setState(() => askAbout = null),
                      ),
                    ],
                  ),
                ),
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
                  maxLines: 4,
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
              side: const BorderSide(color: ColorManager.muted),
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
