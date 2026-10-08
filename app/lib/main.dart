import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'sidecar.dart';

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
      theme: ThemeData.dark(),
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
  bool opened = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialPath != null) open(widget.initialPath!);
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  void open(String path) {
    player.open(Media(path));
    setState(() => opened = true);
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
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          opened
              ? Video(controller: controller, controls: NoVideoControls)
              : Center(
                  child: FilledButton(
                    onPressed: pick,
                    child: const Text('Open video'),
                  ),
                ),
          Positioned(
            top: 16,
            right: 16,
            child: DemoJob(sidecar: widget.sidecar),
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          width: 220,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton(
                onPressed: running ? null : run,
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
        ),
      ),
    );
  }
}
