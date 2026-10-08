import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'sidecar.dart';

const videoExtensions = [
  'mkv', 'mp4', 'm4v', 'mov', 'avi', 'webm', 'ts', 'm2ts', 'mts', 'flv',
  'wmv', 'asf', 'mpg', 'mpeg', 'vob', 'ogv', '3gp',
];

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  Sidecar.start().then(
    (s) => debugPrint('Sidecar ready on port ${s.port}'),
    onError: (Object e) => debugPrint('Sidecar failed: $e'),
  );
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(),
    home: PlayerScreen(initialPath: args.isEmpty ? null : args.first),
  ));
}

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, this.initialPath});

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
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(label: 'Video files', extensions: videoExtensions),
      XTypeGroup(label: 'All files'),
    ]);
    if (file != null) open(file.path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: opened
          ? Video(controller: controller, controls: NoVideoControls)
          : Center(
              child: FilledButton(onPressed: pick, child: const Text('Open video')),
            ),
    );
  }
}
