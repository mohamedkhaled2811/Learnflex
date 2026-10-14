import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// The thumbnail the desktop already made for [video], as the file manager
/// shows it: the freedesktop cache, `~/.cache/thumbnails/<size>/` with the MD5
/// of the file's URI as its name. Null when there is none (the folder was never
/// browsed in a file manager), and on Windows and macOS, which keep theirs
/// elsewhere.
// ponytail: no Thumb::MTime check, so a file replaced in place keeps its old
// still until the desktop remakes it.
String? systemThumbnail(String video, {String? cacheHome}) {
  if (!Platform.isLinux) return null;
  final env = Platform.environment;
  final cache = cacheHome ?? env['XDG_CACHE_HOME'] ?? '${env['HOME']}/.cache';
  final name = '${md5.convert(utf8.encode(Uri.file(video).toString()))}.png';
  for (final size in const ['x-large', 'large', 'normal']) {
    final file = File('$cache/thumbnails/$size/$name');
    if (file.existsSync()) return file.path;
  }
  return null;
}
