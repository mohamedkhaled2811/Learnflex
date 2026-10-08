import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'glass.dart';
import 'sidecar.dart';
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
  SubtitleTrack subtitle = SubtitleTrack.no();
  final askFocus = FocusNode();
  String? mediaId;
  Duration? resumeAt; // saved position offered after opening, until answered
  late final Timer saver;
  late final StreamSubscription<bool> pauses;

  NativePlayer get mpv => player.platform as NativePlayer;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(onKey);
    saver = Timer.periodic(const Duration(seconds: 5), (_) {
      if (player.state.playing) savePosition();
    });
    pauses = player.stream.playing.listen((playing) {
      if (!playing) savePosition();
    });
    if (widget.initialPath != null) open(widget.initialPath!);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(onKey);
    saver.cancel();
    pauses.cancel();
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
      subtitle = SubtitleTrack.no();
      mediaId = null;
      resumeAt = null;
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
      });
    } catch (e) {
      debugPrint('media/open failed: $e');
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
  // R, S, B, L, [ and ] come with the subtitle overlay (P1-8).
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
      _ when repeat => null,
      LogicalKeyboardKey.space => player.playOrPause,
      LogicalKeyboardKey.keyA => ask,
      LogicalKeyboardKey.keyT => togglePanel,
      LogicalKeyboardKey.keyF => toggleFullscreen,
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
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    path?.split(RegExp(r'[/\\]')).last ?? 'No file open',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (resumeAt != null)
            Positioned(
              left: 28,
              bottom: 140,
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
              subtitle: subtitle,
              onSubtitle: (t) => setState(() => subtitle = t),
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
