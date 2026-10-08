import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'card_view.dart';
import 'glass.dart';
import 'languages.dart';
import 'overlay.dart';
import 'settings_screen.dart';
import 'sidecar.dart';
import 'subtitles.dart';
import 'theme.dart';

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

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final sidecar = Sidecar.start();
  sidecar.then(
    (s) => debugPrint('Sidecar ready on port ${s.port}'),
    onError: (Object e) => debugPrint('Sidecar failed: $e'),
  );
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: cinemaGlassTheme(),
      home: PlayerScreen(
        sidecar: sidecar,
        initialPath: args.isEmpty ? null : args.first,
      ),
    ),
  );
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.sidecar, this.initialPath});

  final Future<Sidecar> sidecar;
  final String? initialPath;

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
  ({Cue cue, String word})? picked; // last clicked word
  Map<String, dynamic>? pickedCard;
  String? pickedError;
  final cardCache = <String, Map<String, dynamic>>{}; // '$sourceId:$cue:$word'
  StreamSubscription<Duration>? slowReplay;
  final askFocus = FocusNode();
  String? mediaId;
  Duration? resumeAt; // saved position offered after opening, until answered
  late final Timer saver;
  late final StreamSubscription<bool> pauses;
  late final StreamSubscription<String> errors;
  // First libmpv error for the open file, with ffprobe's view of it. Shown once per file.
  String? playError;
  Map<String, dynamic>? probe;
  bool errorDismissed = false;

  NativePlayer get mpv => player.platform as NativePlayer;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(onKey);
    Duration? lastPosition;
    saver = Timer.periodic(const Duration(seconds: 5), (_) {
      final s = player.state;
      if (!s.playing) return;
      savePosition();
      // Some damaged files (e.g. truncated) only make mpv warn, then sit at one spot forever.
      if (s.position == lastPosition && !s.buffering && !s.completed) {
        onPlayError(
          'Playback is stuck at ${clock(s.position)}. '
          'The file may be damaged or incomplete.',
        );
      }
      lastPosition = s.position;
    });
    pauses = player.stream.playing.listen((playing) {
      if (!playing) savePosition();
    });
    errors = player.stream.error.listen(onPlayError);
    if (widget.initialPath != null) open(widget.initialPath!);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(onKey);
    saver.cancel();
    pauses.cancel();
    errors.cancel();
    slowReplay?.cancel();
    savePosition();
    askFocus.dispose();
    player.dispose();
    super.dispose();
  }

  void open(String path) {
    savePosition();
    player.open(Media(path));
    setLoop(null, null); // mpv keeps ab-loop across files
    setState(() {
      this.path = path;
      sources = [];
      source = null;
      cues = [];
      subtitleStatus = null;
      nativeSource = null;
      nativeCues = [];
      offset = Duration.zero;
      sourceId = null;
      picked = null;
      pickedCard = null;
      mediaId = null;
      resumeAt = null;
      playError = null;
      probe = null;
      errorDismissed = false;
    });
    register(path);
  }

  /// Tells the sidecar about the file and offers its saved position. Playback never waits for this.
  Future<void> register(String path) async {
    try {
      final sidecar = await widget.sidecar;
      final media = await sidecar.send('POST', '/media/open', {'path': path});
      if (!mounted || this.path != path) return;
      final saved = Duration(milliseconds: media['last_position_ms'] as int);
      setState(() {
        mediaId = media['media_id'] as String;
        if (saved > const Duration(seconds: 5)) resumeAt = saved;
        sources = (media['subtitle_sources'] as List).cast<SubSource>();
        offset = Duration(milliseconds: media['subtitle_offset_ms'] as int);
      });
      final pick = defaultSource(sources, targetLang);
      if (pick != null) selectSource(pick);
      final second = defaultSource(
        sources.where((x) => !sameSource(x, pick)).toList(),
        nativeLang,
        untaggedCounts: false,
      );
      if (second != null) selectNative(second);
    } catch (e) {
      debugPrint('media/open failed: $e');
    }
  }

  Future<(int, List<Cue>)> fetchCues(SubSource s) async {
    final sidecar = await widget.sidecar;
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
    setState(() {
      source = s;
      cues = [];
      subtitleStatus = s == null ? null : 'Loading subtitles…';
    });
    if (s == null || mediaId == null) return;
    try {
      final (id, loaded) = await fetchCues(s);
      if (!mounted || this.path != path || !sameSource(source, s)) return;
      setState(() {
        sourceId = id;
        cues = loaded;
        subtitleStatus = loaded.isEmpty
            ? 'No subtitle lines in this source'
            : '${loaded.length} subtitle lines';
      });
    } catch (e) {
      if (mounted && sameSource(source, s)) {
        setState(() => subtitleStatus = "Couldn't load subtitles: $e");
      }
    }
  }

  Future<void> loadSubtitleFile() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Subtitles',
          extensions: ['srt', 'vtt', 'ass', 'ssa', 'sub'],
        ),
        XTypeGroup(label: 'All files'),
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
      final sidecar = await widget.sidecar;
      final info = await sidecar.send('POST', '/media/probe', {'path': path});
      if (mounted && this.path == path) setState(() => probe = info);
    } catch (e) {
      if (mounted && this.path == path) setState(() => probe = {'error': '$e'});
    }
  }

  void savePosition() {
    final id = mediaId;
    final s = player.state;
    // Not before the user answered the resume offer, or we'd overwrite the saved spot.
    if (id == null || resumeAt != null || s.duration == Duration.zero) return;
    final finished = s.duration - s.position < const Duration(seconds: 10);
    final ms = finished ? 0 : s.position.inMilliseconds;
    widget.sidecar
        .then<void>(
          (c) => c.send('PUT', '/media/$id/position', {'position_ms': ms}),
        )
        .catchError((Object e) => debugPrint('save position failed: $e'));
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
      subtitleStatus = 'Subtitle offset ${v > 0 ? '+' : ''}$v ms';
    });
    final id = mediaId;
    if (id == null) return;
    widget.sidecar
        .then<void>(
          (c) => c.send('PUT', '/media/$id/offset', {
            'offset_ms': offset.inMilliseconds,
          }),
        )
        .catchError((Object e) => debugPrint('save offset failed: $e'));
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
      final sidecar = await widget.sidecar;
      if (mounted) await showProviderSettings(context, sidecar);
    } catch (e) {
      debugPrint('settings: $e');
    }
  }

  /// Shows the word's card, made on demand by the sidecar (cached per line and word).
  Future<void> onWord(Cue cue, String word) async {
    player.pause(); // ponytail: always pauses; a "pause on click" switch can join settings later
    final id = sourceId;
    final key = '$id:${cue.index}:${word.toLowerCase()}';
    setState(() {
      picked = (cue: cue, word: word);
      pickedCard = cardCache[key];
      pickedError = null;
      panelOpen = true;
    });
    if (pickedCard != null || id == null) return;
    bool stillPicked() => mounted && picked?.cue == cue && picked?.word == word;
    try {
      final sidecar = await widget.sidecar;
      final card = await sidecar.send('POST', '/cards/single', {
        'source_id': id,
        'cue_index': cue.index,
        'term': word,
      });
      cardCache[key] = card;
      if (stillPicked()) setState(() => pickedCard = card);
    } catch (e) {
      if (stillPicked()) setState(() => pickedError = '$e');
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
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Video files', extensions: videoExtensions),
        XTypeGroup(label: 'All files'),
      ],
    );
    if (file != null) open(file.path);
  }

  @override
  Widget build(BuildContext context) {
    const inset = Tokens.inset;
    // The control bar stops short of the panel so the panel's column stays clear.
    final besidePanel = panelOpen ? Tokens.panelWidth + inset + 44 : 28.0;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: path != null
                ? Video(
                    controller: controller,
                    controls: NoVideoControls,
                    // The app draws its own clickable subtitles (P1-8).
                    subtitleViewConfiguration: const SubtitleViewConfiguration(
                      visible: false,
                    ),
                  )
                : Center(
                    child: FilledButton(
                      onPressed: pick,
                      child: const Text('Open video'),
                    ),
                  ),
          ),
          Positioned(
            top: inset,
            left: 28,
            right: panelOpen ? besidePanel : inset + 44 + 14,
            child: Row(
              children: [
                const GlassPanel(
                  radius: 22,
                  child: CtlButton(
                    label: 'Back to library',
                    child: Icon(Icons.chevron_left_rounded),
                  ),
                ),
                const SizedBox(width: 8),
                GlassPanel(
                  radius: 22,
                  child: CtlButton(
                    label: 'Settings',
                    onPressed: openSettings,
                    child: const Icon(Icons.tune_rounded, size: 20),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        path?.split(RegExp(r'[/\\]')).last ?? 'No file open',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      if (subtitleStatus != null)
                        Text(
                          subtitleStatus!,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Tokens.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (resumeAt != null)
            Positioned(
              left: 28,
              top: 100,
              child: GlassPanel(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(18, 4, 4, 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Resume from ${clock(resumeAt!)}?'),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => answerResume(true),
                      child: const Text('Resume'),
                    ),
                    CtlButton(
                      label: 'Start over',
                      onPressed: () => answerResume(false),
                      child: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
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
            left: 28,
            right: besidePanel,
            bottom: 140,
            child: Center(
              child: SubtitleOverlay(
                player: player,
                cues: cues,
                native: showNative ? nativeCues : const [],
                nativeRtl: isRtl(nativeLang),
                offset: offset,
                blur: blur,
                onWord: onWord,
              ),
            ),
          ),
          Positioned(
            left: 28,
            right: besidePanel,
            bottom: 28,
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
              nativeSource: nativeSource,
              onNative: selectNative,
              blur: blur,
              onBlur: () => setState(() => blur = !blur),
              onReplay: replayLine,
              onReplaySlow: () => replayLine(slow: true),
            ),
          ),
          if (!panelOpen)
            Positioned(
              top: inset,
              right: inset,
              child: GlassPanel(
                radius: 22,
                child: CtlButton(
                  label: 'Show panel (T)',
                  onPressed: togglePanel,
                  child: const Icon(Icons.chevron_left_rounded),
                ),
              ),
            ),
          if (panelOpen)
            Positioned(
              top: inset,
              right: inset,
              bottom: inset,
              width: Tokens.panelWidth,
              child: GlassPanel(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        PillTabs(
                          labels: const ['Feed', 'Cards', 'Chat'],
                          selected: tab,
                          onChanged: (i) => setState(() => tab = i),
                        ),
                        const Spacer(),
                        CtlButton(
                          label: 'Hide panel (T)',
                          onPressed: togglePanel,
                          child: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: ListView(
                        children: [
                          if (picked case final p?) ...[
                            WordCard(
                              cue: p.cue,
                              word: p.word,
                              card: pickedCard,
                              error: pickedError,
                              nativeRtl: isRtl(nativeLang),
                              onReplay: () {
                                player.seek(p.cue.start + offset);
                                player.play();
                              },
                              onRetry: () => onWord(p.cue, p.word),
                            ),
                            const SizedBox(height: 12),
                          ],
                          DemoJob(sidecar: widget.sidecar),
                          const SizedBox(height: 12),
                          const Text(
                            'Word cards and answers will appear here.',
                            style: TextStyle(color: Tokens.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _AskBox(focusNode: askFocus),
                  ],
                ),
              ),
            ),
        ],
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

  static String _stream(Map<String, dynamic> s) {
    final w = s['width'], h = s['height'], ch = s['channels'];
    return [
      '#${s['index']} ${s['type']}',
      [s['codec'], if (s['profile'] != null) '(${s['profile']})'].join(' '),
      if (w != null && h != null) '$w×$h',
      s['pix_fmt'],
      if (ch != null) '$ch ch',
      s['language'],
    ].whereType<String>().join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: Tokens.muted);
    final p = probe;
    final streams = (p?['streams'] as List?)?.cast<Map<String, dynamic>>();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: GlassPanel(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Can't play this file",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(message, style: muted),
            const SizedBox(height: 16),
            if (p == null)
              const Text('Reading the file…', style: muted)
            else ...[
              if (p['container'] != null) Text('Container: ${p['container']}'),
              for (final s in streams ?? const []) Text(_stream(s)),
              if (p['error'] != null) ...[
                const SizedBox(height: 8),
                Text(
                  'ffprobe: ${p['error']}',
                  style: muted,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: onDismiss,
                  child: const Text('Keep watching'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: onOpenOther,
                  child: const Text('Open another file'),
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

  final Future<Sidecar> sidecar;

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
      final sidecar = await widget.sidecar;
      await for (final e in sidecar.events('/demo/progress')) {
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            onPressed: running ? null : run,
            style: OutlinedButton.styleFrom(
              foregroundColor: Tokens.text,
              side: const BorderSide(color: Tokens.muted),
            ),
            child: const Text('Run demo job'),
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: progress),
            Text('${(progress! * 100).round()}%', textAlign: TextAlign.end),
          ],
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.redAccent)),
        ],
      ),
    );
  }
}

class _AskBox extends StatelessWidget {
  const _AskBox({required this.focusNode});

  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 4, 4, 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              focusNode: focusNode,
              style: TextStyle(fontSize: 15, color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Ask anything about this scene',
                hintStyle: TextStyle(color: Tokens.muted),
                border: InputBorder.none,
              ),
            ),
          ),
          CtlButton(
            label: 'Send',
            background: Tokens.accent,
            child: Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
