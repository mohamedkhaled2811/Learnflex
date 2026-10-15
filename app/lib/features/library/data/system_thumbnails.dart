import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:learnflex/core/design/assets_manager.dart';

/// The thumbnail the desktop already made for [video], as the file manager
/// shows it: the freedesktop cache, `~/.cache/thumbnails/<size>/` with the MD5
/// of the file's URI as its name. Null when there is none (the folder was never
/// browsed in a file manager), and on Windows and macOS, which keep theirs
/// elsewhere.
// ponytail: no Thumb::MTime check, so a file replaced in place keeps its old
// still until the desktop remakes it.
String? systemThumbnail(String video, {String? cacheHome}) {
  if (!Platform.isLinux) return null;
  final cache = cacheHome ?? ThumbnailPath.cacheHomeIn(Platform.environment);
  final hash = md5
      .convert(utf8.encode(Uri.file(video).toString()))
      .toString();
  for (final size in ThumbnailPath.sizes) {
    final file = File(ThumbnailPath.fileIn(cache, size, hash));
    if (file.existsSync()) return file.path;
  }
  return null;
}
