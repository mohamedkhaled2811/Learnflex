import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// The Python sidecar, started on a free local port with a random token.
///
/// We hold its stdin open; when this process exits or crashes the OS closes
/// it and the sidecar (started with --watch-stdin) exits too.
class Sidecar {
  Sidecar._(this.process, this.port, this.token);

  final Process process;
  final int port;
  final String token;

  Uri uri(String path) => Uri.parse('http://127.0.0.1:$port$path');

  Map<String, String> get headers => {'Authorization': 'Bearer $token'};

  /// A JSON request; returns the decoded JSON object, throws on any non-200.
  Future<Map<String, dynamic>> send(
    String method,
    String path, [
    Object? body,
  ]) async {
    final client = HttpClient();
    try {
      final req = await client.openUrl(method, uri(path));
      headers.forEach(req.headers.set);
      if (body != null) {
        req.headers.contentType =
            ContentType.json; // utf-8, for non-ASCII paths
        req.write(jsonEncode(body));
      }
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) throw SidecarError.from(res.statusCode, text);
      return jsonDecode(text) as Map<String, dynamic>;
    } finally {
      client.close();
    }
  }

  /// Server-Sent Events from [path], one decoded JSON object per `data:` line.
  // ponytail: single-line `data:` only; the sidecar always sends one JSON line per event.
  /// A GET, or a POST with a JSON [body].
  Stream<Map<String, dynamic>> events(String path, {Object? body}) async* {
    final client = HttpClient();
    try {
      final req = await client.openUrl(
        body == null ? 'GET' : 'POST',
        uri(path),
      );
      headers.forEach(req.headers.set);
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      final res = await req.close();
      if (res.statusCode != 200) {
        throw SidecarError.from(
          res.statusCode,
          await res.transform(utf8.decoder).join(),
        );
      }
      final lines = res.transform(utf8.decoder).transform(const LineSplitter());
      await for (final line in lines) {
        if (line.startsWith('data:')) {
          yield jsonDecode(line.substring(5)) as Map<String, dynamic>;
        }
      }
    } finally {
      client.close(force: true);
    }
  }

  static Future<Sidecar> start() async {
    // ponytail: port can be taken between close and the sidecar binding it; retry if it ever shows up.
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();

    final rng = Random.secure();
    final token = base64Url.encode(List.generate(32, (_) => rng.nextInt(256)));
    final dataDir = (await getApplicationSupportDirectory()).path;

    final (exe, args) = _command();
    final process = await Process.start(exe, [
      ...args,
      // `=` form: the token can start with '-', which argparse would read as a flag.
      '--port=$port', '--token=$token', '--data-dir=$dataDir', '--watch-stdin',
    ]);
    // Drain output, or the sidecar blocks once the pipe buffer fills.
    process.stdout
        .transform(utf8.decoder)
        .listen((s) => debugPrint('[sidecar] $s'));
    process.stderr
        .transform(utf8.decoder)
        .listen((s) => debugPrint('[sidecar] $s'));

    final sidecar = Sidecar._(process, port, token);
    await sidecar._waitForHealth(process.exitCode);
    return sidecar;
  }

  Future<void> _waitForHealth(Future<int> exited) async {
    var dead = false;
    exited.then((_) => dead = true);
    final client = HttpClient();
    try {
      for (var i = 0; i < 300 && !dead; i++) {
        try {
          final req = await client.getUrl(uri('/health'));
          headers.forEach(req.headers.set);
          final res = await req.close();
          await res.drain<void>();
          if (res.statusCode == 200) return;
        } on SocketException {
          // Not listening yet.
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    } finally {
      client.close();
    }
    process.kill();
    throw StateError(
      dead
          ? 'Sidecar exited during startup'
          : 'Sidecar did not answer /health in 30 s',
    );
  }

  /// Packaged: the PyInstaller build next to the executable (tools/build_sidecar.sh).
  /// Dev: the repo's sidecar venv, found by walking up from the executable.
  static (String, List<String>) _command() {
    var dir = File(Platform.resolvedExecutable).parent;
    final frozen = File(
      '${dir.path}/learnflex-sidecar/learnflex-sidecar${Platform.isWindows ? '.exe' : ''}',
    );
    if (frozen.existsSync()) return (frozen.path, []);
    while (dir.parent.path != dir.path) {
      final main = File('${dir.path}/sidecar/main.py');
      if (main.existsSync()) {
        final python = Platform.isWindows
            ? '${dir.path}/sidecar/.venv/Scripts/python.exe'
            : '${dir.path}/sidecar/.venv/bin/python';
        return (python, [main.path]);
      }
      dir = dir.parent;
    }
    throw StateError(
      'sidecar/main.py not found above ${Platform.resolvedExecutable}',
    );
  }
}

/// A non-200 from the sidecar; [message] is FastAPI's `detail` when there is one.
class SidecarError implements Exception {
  SidecarError(this.status, this.message);

  factory SidecarError.from(int status, String body) {
    try {
      return SidecarError(status, '${(jsonDecode(body) as Map)['detail']}');
    } on FormatException {
      return SidecarError(status, body);
    }
  }

  final int status;
  final String message;

  @override
  String toString() => message;
}
