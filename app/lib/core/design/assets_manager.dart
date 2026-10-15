import 'dart:io';

/// Joins a catalog fragment onto a directory found at runtime, in the separator
/// this platform uses.
///
/// Every fragment is written with '/', so it reads the same everywhere and the
/// shape tests can reject a backslash. This join is the one place that knows
/// the platform, and it rewrites the fragment as it goes, so a finished path is
/// native throughout instead of mixing separators.
String _join(String directory, String fragment) {
  // A directory can arrive with its separator already on it, and at a drive
  // root there is nothing to add.
  final base = directory.endsWith(Platform.pathSeparator)
      ? directory
      : '$directory${Platform.pathSeparator}';
  return '$base${fragment.replaceAll('/', Platform.pathSeparator)}';
}

/// The folders a bundled asset path is built from.
///
/// An asset path is relative to the Flutter package root, exactly as
/// `pubspec.yaml` declares it, so it reads the same on every platform.
abstract final class AssetDirectory {
  /// The bundle root: the prefix every `assets:` entry is written against.
  static const root = 'assets';

  static const logo = '$root/logo';
  static const fonts = '$root/fonts';
}

/// The files shipped inside the bundle.
abstract final class AssetPath {
  /// The Linux window icon, set while the system title bar is hidden.
  static const appIconPng = '${AssetDirectory.logo}/app_icon.png';

  /// The same mark as source; `LogoMark` draws its paths instead of loading it.
  static const appIconSvg = '${AssetDirectory.logo}/app_icon.svg';

  /// The families in the `fonts:` block of `pubspec.yaml`. Flutter resolves a
  /// font by family name, so nothing opens these by path; they are listed to
  /// keep every asset location in one place.
  static const outfitFont = '${AssetDirectory.fonts}/Outfit-Variable.ttf';
  static const notoNaskhArabicFont =
      '${AssetDirectory.fonts}/NotoNaskhArabic-Variable.ttf';
}

/// What the app writes into the directory it owns on disk:
/// `getApplicationSupportDirectory()`, which it also passes to the sidecar as
/// `--data-dir`, so both processes agree on where the data lives.
///
/// These are names inside that directory, not finished paths, and no resolver
/// joins them: only the sidecar opens these files, from the data directory it
/// was given.
abstract final class AppDataPath {
  /// The sidecar's database. It is created and migrated before the sidecar
  /// starts serving.
  static const database = 'learnflex.sqlite';

  /// The speech-recognition model cache, filled on the first transcription and
  /// read from disk (offline) on every load after that.
  static const whisper = 'whisper';
}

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
  static String mainIn(String repositoryRoot) => _join(repositoryRoot, main);

  /// The interpreter that runs [mainIn], from the same `uv` environment.
  static String pythonIn(String repositoryRoot, {required bool windows}) =>
      _join(repositoryRoot, windows ? pythonWindows : pythonUnix);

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
        ? _join(Directory(executableDirectory).parent.path, macOsResources)
        : executableDirectory;
    return _join(
      _join(base, bundledFolder),
      '$bundledName${windows ? windowsExecutable : ''}',
    );
  }
}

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
      _join(environment[homeVariable] ?? '', fallback);

  /// The still the desktop keeps for a file whose URI hashes to [hash], at
  /// [size], under the [cacheHome] the desktop uses.
  static String fileIn(String cacheHome, String size, String hash) =>
      _join(_join(cacheHome, folder), _join(size, '$hash$extension'));
}

/// Where an export of the learner's words goes.
abstract final class ExportPath {
  /// The file name the CSV save dialog suggests.
  static const csvName = 'learnflex-vocabulary.csv';

  /// The folder of Obsidian notes, created inside the folder the learner picks.
  static const obsidianFolder = 'Learnflex';

  /// The folder the notes go in, inside the [directory] the learner picked.
  static String obsidianIn(String directory) =>
      _join(directory, obsidianFolder);
}
