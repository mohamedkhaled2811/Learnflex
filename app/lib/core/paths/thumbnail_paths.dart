import 'path_join.dart';

/// The desktop's thumbnail cache, which the library borrows: on Linux a file
/// manager leaves a still per video in `~/.cache/thumbnails/<size>/`, named by
/// the MD5 of the file's URI.
abstract final class ThumbnailPath {
  /// The folder under the cache home.
  static const folder = 'thumbnails';

  /// The base directory when the cache-home variable is unset.
  static const fallback = '.cache';

  /// The variable that overrides the base directory, and the one it falls back
  /// to.
  static const cacheHomeVariable = 'XDG_CACHE_HOME';
  static const homeVariable = 'HOME';

  /// Probed largest first; the first file found wins.
  static const sizes = ['x-large', 'large', 'normal'];

  static const extension = '.png';

  /// The base directory the desktop keeps its thumbnails under, from
  /// [environment]: `$XDG_CACHE_HOME` when it is set, otherwise `.cache` under
  /// `$HOME`.
  static String cacheHomeIn(Map<String, String> environment) =>
      environment[cacheHomeVariable] ??
      joinPath(environment[homeVariable] ?? '', fallback);

  /// The still the desktop keeps for a file whose URI hashes to [hash], at
  /// [size], under the [cacheHome] the desktop uses.
  static String fileIn(String cacheHome, String size, String hash) =>
      joinPath(joinPath(cacheHome, folder), joinPath(size, '$hash$extension'));
}
