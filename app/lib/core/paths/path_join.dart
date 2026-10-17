import 'dart:io';

/// Joins a catalog fragment onto a directory found at runtime, in the separator
/// this platform uses.
///
/// Every fragment is written with '/', so it reads the same everywhere and the
/// shape tests can reject a backslash. This join is the one place that knows
/// the platform, and it rewrites the fragment as it goes, so a finished path is
/// native throughout instead of mixing separators.
String joinPath(String directory, String fragment) {
  // A directory can arrive with its separator already on it, and at a drive
  // root there is nothing to add.
  final base = directory.endsWith(Platform.pathSeparator)
      ? directory
      : '$directory${Platform.pathSeparator}';
  return '$base${fragment.replaceAll('/', Platform.pathSeparator)}';
}
