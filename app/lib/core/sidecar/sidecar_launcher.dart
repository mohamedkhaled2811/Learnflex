import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/sidecar/error/sidecar_startup_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:path_provider/path_provider.dart';

/// Polls health within one total startup budget, passing each attempt its
/// remaining time so an in-flight request cannot outlast startup.
Future<void> waitForSidecarHealth({
  required Future<bool> Function(Duration remaining) checkHealth,
  required Future<int> processExitCode,
  Duration startupTimeout = const Duration(seconds: 30),
  Duration retryInterval = const Duration(milliseconds: 100),
}) async {
  final elapsed = Stopwatch()..start();
  var processExited = false;
  processExitCode.then((_) => processExited = true);

  while (!processExited) {
    final remaining = startupTimeout - elapsed.elapsed;
    if (remaining <= Duration.zero) break;

    try {
      if (await checkHealth(remaining).timeout(remaining)) return;
    } on NetworkFailure {
      // A not-yet-ready sidecar is expected to refuse early health checks.
    } on TimeoutException {
      // The overall startup deadline expired during an attempt.
    }

    if (processExited) break;
    final timeLeft = startupTimeout - elapsed.elapsed;
    if (timeLeft <= Duration.zero) break;
    await Future<void>.delayed(
      timeLeft < retryInterval ? timeLeft : retryInterval,
    );
  }

  elapsed.stop();
  throw SidecarStartupException(
    processExited
        ? 'Sidecar exited during startup'
        : 'Sidecar did not answer /health in ${startupTimeout.inSeconds} s',
  );
}

/// Owns the sidecar process; keeping its stdin open keeps `--watch-stdin` alive.
class SidecarLauncher {
  SidecarLauncher._({
    required this.port,
    required this.token,
    required this._process,
  }) : client = SidecarClient(port, token);

  final int port;
  final String token;
  final Process _process;
  final SidecarClient client;
  bool _stopped = false;

  static Future<SidecarLauncher> start() async {
    // The reservation is released before the sidecar binds, leaving a small race.
    late final ServerSocket socket;
    try {
      socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    } on SocketException catch (error) {
      throw SidecarStartupException(
        'Could not reserve a local port: ${error.message}',
      );
    }
    final port = socket.port;
    await socket.close();

    final rng = Random.secure();
    final token = base64Url.encode(List.generate(32, (_) => rng.nextInt(256)));
    final dataDir = (await getApplicationSupportDirectory()).path;

    final (exe, args) = _command();
    late final Process process;
    try {
      process = await Process.start(exe, [
        ...args,
        // `=` form: the token can start with '-', which argparse would read as a flag.
        '--port=$port',
        '--token=$token',
        '--data-dir=$dataDir',
        '--watch-stdin',
      ]);
    } on ProcessException catch (error) {
      throw SidecarStartupException(
        'Could not start sidecar: ${error.message}',
      );
    }
    // Drain output, or the sidecar blocks once the pipe buffer fills.
    process.stdout
        .transform(utf8.decoder)
        .listen((s) => debugPrint('[sidecar] $s'));
    process.stderr
        .transform(utf8.decoder)
        .listen((s) => debugPrint('[sidecar] $s'));

    final launcher = SidecarLauncher._(
      port: port,
      token: token,
      process: process,
    );
    try {
      await launcher._waitForHealth(process.exitCode);
      return launcher;
    } catch (_) {
      launcher.client.close();
      process.kill();
      rethrow;
    }
  }

  Future<void> _waitForHealth(Future<int> exited) async {
    await waitForSidecarHealth(
      checkHealth: (remaining) => client.checkHealth(timeout: remaining),
      processExitCode: exited,
    );
  }

  /// Closes the sidecar's stdin; `--watch-stdin` makes it exit on EOF.
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;

    try {
      await _process.stdin.close();
    } on SocketException {
      // The process may already have closed its input while exiting.
    }
    await _process.exitCode;
  }

  /// Uses the packaged sidecar when present, otherwise the repository's dev venv.
  static (String, List<String>) _command() {
    var dir = File(Platform.resolvedExecutable).parent;
    // Next to the executable; on macOS in the bundle's Contents/Resources, since
    // codesign refuses Contents/MacOS holding anything but code.
    final packaged = Platform.isMacOS
        ? '${dir.parent.path}/Resources'
        : dir.path;
    final frozen = File(
      '$packaged/learnflex-sidecar/learnflex-sidecar${Platform.isWindows ? '.exe' : ''}',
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
    throw SidecarStartupException(
      'sidecar/main.py not found above ${Platform.resolvedExecutable}',
    );
  }
}
