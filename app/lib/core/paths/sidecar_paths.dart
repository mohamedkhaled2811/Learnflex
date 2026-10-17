import 'dart:io';

import 'path_join.dart';

/// The Python sidecar: the development checkout, or the frozen bundle released
/// beside the app.
///
/// The constants are fragments under a directory found at runtime; the
/// resolvers below join them onto it. The launcher keeps the discovery — the
/// walk up to the repository root, the existence checks — and none of the
/// string assembly.
abstract final class SidecarPath {
  /// The repository folder, and the entry point Python runs in development.
  static const root = 'sidecar';
  static const main = '$root/main.py';

  /// The development interpreter in the `uv` environment (`uv sync` makes it).
  static const pythonWindows = '$root/.venv/Scripts/python.exe';
  static const pythonUnix = '$root/.venv/bin/python';

  /// The PyInstaller bundle `tools/build_sidecar.sh` produces, copied next to
  /// the app executable. macOS keeps it in the bundle's `Contents/Resources`,
  /// beside `Contents/MacOS`, since codesign allows only code in the latter.
  static const bundledFolder = 'learnflex-sidecar';

  /// The executable inside [bundledFolder]; PyInstaller names both with
  /// `--name`.
  static const bundledName = 'learnflex-sidecar';

  /// The macOS folder holding [bundledFolder], as a sibling of
  /// `Contents/MacOS`.
  static const macOsResources = 'Resources';

  /// The suffix the frozen bundle carries only on Windows.
  static const windowsExecutable = '.exe';

  /// The entry point inside the [repositoryRoot] the launcher walked up to.
  static String mainIn(String repositoryRoot) =>
      joinPath(repositoryRoot, main);

  /// The interpreter that runs [mainIn], from the same `uv` environment.
  static String pythonIn(String repositoryRoot, {required bool windows}) =>
      joinPath(repositoryRoot, windows ? pythonWindows : pythonUnix);

  /// The frozen sidecar shipped beside the app executable, which sits in
  /// [executableDirectory].
  ///
  /// On macOS that directory is `Contents/MacOS`, and the bundle goes in its
  /// sibling `Contents/Resources`: codesign refuses anything but code beside
  /// the executable.
  static String packagedBinaryIn(
    String executableDirectory, {
    required bool macOS,
    required bool windows,
  }) {
    final base = macOS
        ? joinPath(Directory(executableDirectory).parent.path, macOsResources)
        : executableDirectory;
    return joinPath(
      joinPath(base, bundledFolder),
      '$bundledName${windows ? windowsExecutable : ''}',
    );
  }
}
