/// The path catalog in `core/paths/` is only worth having if it points at
/// things that are really there. A typo, or an asset that moved or was renamed,
/// would otherwise stay invisible until the screen that draws it came up blank.
///
/// These tests read the checkout and `pubspec.yaml` and hold the catalog to
/// both. Everything here runs from the package root, as `arb_test.dart` does.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/paths/app_data_paths.dart';
import 'package:learnflex/core/paths/asset_paths.dart';
import 'package:learnflex/core/paths/export_paths.dart';
import 'package:learnflex/core/paths/sidecar_paths.dart';
import 'package:learnflex/core/paths/thumbnail_paths.dart';

/// The bundled folders and files, by the name the code calls them. Spelled out
/// because Dart cannot walk a class's members: a new constant gets its check by
/// being added here.
const _bundled = <String, String>{
  'AssetDirectory.root': AssetDirectory.root,
  'AssetDirectory.logo': AssetDirectory.logo,
  'AssetDirectory.fonts': AssetDirectory.fonts,
  'AssetPath.appIconPng': AssetPath.appIconPng,
  'AssetPath.appIconSvg': AssetPath.appIconSvg,
  'AssetPath.outfitFont': AssetPath.outfitFont,
  'AssetPath.notoNaskhArabicFont': AssetPath.notoNaskhArabicFont,
};

/// Just the files in [_bundled], which are what `pubspec.yaml` registers.
const _assetFiles = <String>{
  AssetPath.appIconPng,
  AssetPath.appIconSvg,
  AssetPath.outfitFont,
  AssetPath.notoNaskhArabicFont,
};

/// The fragments the app joins onto a directory it finds at runtime — the
/// app-support directory, the folder above the executable, or the environment.
/// No test can open one, so only their shape is checked.
///
/// The suffixes and env-var names beside them (`SidecarPath.windowsExecutable`,
/// `ThumbnailPath.extension`, `ThumbnailPath.sizes`) are left out: they are not
/// locations.
const _runtimeFragments = <String, String>{
  'AppDataPath.database': AppDataPath.database,
  'AppDataPath.whisper': AppDataPath.whisper,
  'ExportPath.csvName': ExportPath.csvName,
  'ExportPath.obsidianFolder': ExportPath.obsidianFolder,
  'SidecarPath.root': SidecarPath.root,
  'SidecarPath.main': SidecarPath.main,
  'SidecarPath.pythonWindows': SidecarPath.pythonWindows,
  'SidecarPath.pythonUnix': SidecarPath.pythonUnix,
  'SidecarPath.bundledFolder': SidecarPath.bundledFolder,
  'SidecarPath.bundledName': SidecarPath.bundledName,
  'SidecarPath.macOsResources': SidecarPath.macOsResources,
  'ThumbnailPath.folder': ThumbnailPath.folder,
  'ThumbnailPath.fallback': ThumbnailPath.fallback,
};

/// The asset paths `pubspec.yaml` registers: an `assets:` entry, or the `asset:`
/// of a font. Both start at the package root.
Set<String> declaredAssets(String pubspec) => RegExp(
  r'^\s*-\s+(?:asset:\s+)?(assets/\S+)',
  multiLine: true,
).allMatches(pubspec).map((match) => match.group(1)!).toSet();

/// Every fragment, bundled or runtime, under the name that holds it.
Map<String, String> get allLocations => {..._bundled, ..._runtimeFragments};

/// A string that begins at the bundle root — the value the catalog owns.
final _assetLiteral = RegExp('''['"]assets(?:/|['"])''');

/// The catalog itself, which is where the paths belong. Compared with '/' because
/// a path from the filesystem carries the platform's separator.
bool _isCatalog(String path) =>
    path.replaceAll(r'\', '/').contains('/core/paths/');

/// A line that carries no code: a line comment, or a continuation line inside a
/// block or doc comment, which opens with `*`. The catalog's own doc comments
/// name assets, and prose is not a path.
bool _isComment(String line) {
  final text = line.trimLeft();
  return text.startsWith('//') || text.startsWith('/*') || text.startsWith('*');
}

/// The separator the resolvers join with. A resolver hands the directory it is
/// given straight back — a caller's own absolute path, in its own form — and
/// only the fragments are rewritten, so an expectation spells the separator out
/// and writes everything after the first one as native.
final separator = Platform.pathSeparator;

void main() {
  test('every location in the catalog is there in the checkout', () {
    for (final MapEntry(key: name, value: path) in _bundled.entries) {
      expect(
        File(path).existsSync() || Directory(path).existsSync(),
        isTrue,
        reason: '$name points at "$path", which is not there',
      );
    }
  });

  test('every asset pubspec.yaml registers is named in the catalog', () {
    final declared = declaredAssets(File('pubspec.yaml').readAsStringSync());
    // Had the parse found nothing, the comparison below would pass by default.
    expect(declared, isNotEmpty, reason: 'no asset in pubspec.yaml was read');

    expect(
      declared.difference(_assetFiles),
      isEmpty,
      reason: 'registered in pubspec.yaml, but missing from the catalog',
    );
  });

  test('no location is absolute, walks up, or uses a backslash', () {
    for (final MapEntry(key: name, value: path) in allLocations.entries) {
      // The app joins fragments with '/', so an absolute path, a '..', or a
      // Windows separator would silently build the wrong location.
      expect(
        path.startsWith('/'),
        isFalse,
        reason: '$name is an absolute path',
      );
      expect(
        RegExp(r'^[A-Za-z]:').hasMatch(path),
        isFalse,
        reason: '$name is an absolute Windows path',
      );
      expect(
        path.split('/'),
        isNot(contains('..')),
        reason: '$name walks up out of its directory',
      );
      expect(
        path.contains(r'\'),
        isFalse,
        reason: '$name uses a backslash, but the app joins with "/"',
      );
    }
  });

  test('a resolver joins its fragments onto the directory it was given', () {
    expect(
      ThumbnailPath.fileIn('/cache', 'large', 'abc123'),
      '/cache${separator}thumbnails${separator}large${separator}abc123.png',
    );
    expect(
      SidecarPath.mainIn('/repo'),
      '/repo${separator}sidecar${separator}main.py',
    );
    expect(
      SidecarPath.pythonIn('/repo', windows: false),
      '/repo${separator}sidecar$separator.venv${separator}bin'
      '${separator}python',
    );
    expect(
      SidecarPath.pythonIn('/repo', windows: true),
      '/repo${separator}sidecar$separator.venv${separator}Scripts'
      '${separator}python.exe',
    );
    expect(ExportPath.obsidianIn('/picked'), '/picked${separator}Learnflex');
  });

  test('the packaged binary sits beside the app, except in a mac bundle', () {
    expect(
      SidecarPath.packagedBinaryIn('/app', macOS: false, windows: false),
      '/app${separator}learnflex-sidecar${separator}learnflex-sidecar',
    );
    expect(
      SidecarPath.packagedBinaryIn('/app', macOS: false, windows: true),
      '/app${separator}learnflex-sidecar${separator}learnflex-sidecar.exe',
    );

    final bundled = SidecarPath.packagedBinaryIn(
      '/App.app/Contents/MacOS',
      macOS: true,
      windows: false,
    );
    expect(
      bundled,
      endsWith(
        '${separator}Resources${separator}learnflex-sidecar'
        '${separator}learnflex-sidecar',
      ),
    );
    // As a sibling of Contents/MacOS, not a folder inside it.
    expect(bundled, isNot(contains('MacOS')));
  });

  test('no asset path is written by hand outside the catalog', () {
    // The bundle root spelled out anywhere else is a second copy of a path the
    // catalog owns, which is how a renamed asset quietly breaks one screen.
    // Only the app's own code is held to this: a test may need to assert what
    // the catalog holds, and quoting that value is not a fork of it.
    final offenders = <String>[];
    final files = Directory('lib').listSync(recursive: true).whereType<File>();
    for (final file in files) {
      if (!file.path.endsWith('.dart') || _isCatalog(file.path)) {
        continue;
      }
      for (final (number, line) in file.readAsLinesSync().indexed) {
        if (_isComment(line) || !_assetLiteral.hasMatch(line)) continue;
        offenders.add('${file.path}:${number + 1}  ${line.trim()}');
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'these name an asset by hand instead of through the catalog:\n'
          '${offenders.join('\n')}',
    );
  });

  test('the thumbnail cache home comes from the environment', () {
    expect(
      ThumbnailPath.cacheHomeIn({'XDG_CACHE_HOME': '/xdg', 'HOME': '/home'}),
      '/xdg',
    );
    expect(
      ThumbnailPath.cacheHomeIn({'HOME': '/home'}),
      '/home$separator.cache',
    );
  });
}
