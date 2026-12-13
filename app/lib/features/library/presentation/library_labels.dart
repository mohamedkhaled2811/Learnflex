import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/presentation/settings_labels.dart';

/// The file's name without its extension, as it is: a video is never
/// renamed, so an `S01E04` file reads `S01E04`, not a bare episode number
/// another show's fourth episode would share.
String videoTitle(LibraryVideo v) => v.title;

/// Splits [title] into the part that names the episode ([primary]) and the
/// trailing run of technical tokens after it ([secondary]: a resolution, a
/// codec, a release suffix), joined with spaces however the title separated
/// them. Spaced codec spellings are merged into one token first (`H 265`,
/// `DDP5 1`, `WEB DL`). The primary keeps the title as written up to the
/// first stripped token. The split is made only when the trailing run is
/// confident — two or more technical tokens, or one strong one (a resolution
/// or a codec) — and something containing a letter stays in front of it.
/// Otherwise the whole title is primary and secondary is null. A trailing
/// media extension is dropped first, so a raw filename splits like the
/// title stored for it.
({String primary, String? secondary}) splitVideoTitle(String title) {
  final trimmed = title.trim().replaceAll(_mediaExtension, '');
  final tokens = _joinSpacedTokens(_tokenize(trimmed));
  final stripped = <_TitleToken>[];
  var anyStrong = false;
  var index = tokens.length - 1;
  while (index >= 0) {
    final token = tokens[index];
    var kind = _classifyToken(token.text);
    if (kind == null &&
        index == tokens.length - 1 &&
        _groupTag.hasMatch(token.text)) {
      kind = _TokenKind.tech;
    }
    if (kind == null) break;
    if (kind == _TokenKind.strong) anyStrong = true;
    stripped.insert(0, token);
    index -= 1;
  }
  final primaryTokens = tokens.sublist(0, index + 1);
  if (stripped.isEmpty || primaryTokens.isEmpty) {
    return (primary: trimmed, secondary: null);
  }
  final primary = trimmed
      .substring(0, stripped.first.start)
      .trim()
      .replaceAll(_trailingSeparators, '');
  final confident =
      _hasLetter.hasMatch(primary) && (stripped.length > 1 || anyStrong);
  if (!confident) return (primary: trimmed, secondary: null);
  return (
    primary: primary,
    secondary: stripped.map((token) => token.text).join(' '),
  );
}

/// One token of a title and where it starts in the title.
typedef _TitleToken = ({String text, int start});

enum _TokenKind { strong, tech, weakYear, bracket }

/// The tokens of [title], with their offsets. Bracketed and parenthesised
/// groups are single tokens, as are dotted technical forms (`H.265`,
/// `DDP5.1`); separators between tokens are skipped. Tokens holding no
/// letter or digit are dropped.
List<_TitleToken> _tokenize(String title) => [
  for (final match in _tokenPattern.allMatches(title))
    if (_hasLetterOrDigit.hasMatch(match.group(0)!))
      (text: match.group(0)!, start: match.start),
];

/// Merges spaced codec spellings into single tokens: `H 265` becomes
/// `H.265`, `DDP5 1` becomes `DDP5.1`, `WEB DL` becomes `WEB-DL`.
List<_TitleToken> _joinSpacedTokens(List<_TitleToken> tokens) {
  final joined = <_TitleToken>[];
  var i = 0;
  while (i < tokens.length) {
    final token = tokens[i];
    final text = token.text;
    final next = i + 1 < tokens.length ? tokens[i + 1].text : '';
    final next2 = i + 2 < tokens.length ? tokens[i + 2].text : '';
    final low = text.toLowerCase();
    String? merged;
    var consumed = 1;
    if (low == 'h' && _codecNumber.hasMatch(next)) {
      merged = 'H.$next';
      consumed = 2;
    } else if (low == 'web' && next.toLowerCase() == 'dl') {
      merged = 'WEB-DL';
      consumed = 2;
    } else if ((low == '10' || low == '8') && next.toLowerCase() == 'bit') {
      merged = '${low}bit';
      consumed = 2;
    } else if (_ddpDigit.hasMatch(low) && _singleDigit.hasMatch(next)) {
      merged = '$text.$next';
      consumed = 2;
    } else if (low == 'dd' &&
        _singleDigit.hasMatch(next) &&
        _singleDigit.hasMatch(next2)) {
      merged = 'DD$next.$next2';
      consumed = 3;
    } else if (low == 'ddp' && _numberDotNumber.hasMatch(next)) {
      merged = 'DDP$next';
      consumed = 2;
    } else if ((low == 'ddp5' || low == 'dd5') && _singleDigit.hasMatch(next)) {
      merged = '$text.$next';
      consumed = 2;
    } else if (low == 'dd' && _numberDotNumber.hasMatch(next)) {
      merged = 'DD$next';
      consumed = 2;
    }
    joined.add(merged == null ? token : (text: merged, start: token.start));
    i += consumed;
  }
  return joined;
}

/// What kind of technical token [token] is, or null when it is part of the
/// title proper. An episode code is never technical; a bracketed group
/// always is; `iT` in that exact case is (an `It` title word is not).
_TokenKind? _classifyToken(String token) {
  if (_episode.hasMatch(token)) return null;
  if (token.startsWith('[') || token.startsWith('(')) {
    return _TokenKind.bracket;
  }
  if (token == 'iT') return _TokenKind.tech;
  final low = token.toLowerCase();
  final base = low.split('-').first;
  if (_strongTokens.contains(low) || _strongTokens.contains(base)) {
    return _TokenKind.strong;
  }
  if (_techTokens.contains(low) ||
      _techTokens.contains(base) ||
      _fps.hasMatch(low) ||
      _numberDotNumber.hasMatch(low)) {
    return _TokenKind.tech;
  }
  if (_year.hasMatch(token)) return _TokenKind.weakYear;
  if (_bareResolution.hasMatch(token)) {
    final value = int.parse(token);
    if (value >= _bareResolutionMin && value <= _bareResolutionMax) {
      return _TokenKind.tech;
    }
  }
  return null;
}

/// Tokens of a title: a bracketed or parenthesised group, a dotted
/// technical form (`H.265-GROUP`, `DDP5.1`), a bare `<digit>.<digit>`, or
/// a run of word characters. Dots, spaces and underscores separate tokens.
final _tokenPattern = RegExp(
  r'\[[^\]]*\]|\([^)]*\)'
  r'|(?:[HX]\.26[45]|DDP\d\.\d|DD\d\.\d)(?:-[A-Za-z0-9]+)?'
  r'|\d\.\d(?!\d)'
  r'|[^\s._\[\]()]+',
);

/// A letter or digit in any script.
final _hasLetterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Separators trailing the primary, trimmed off its end.
final _trailingSeparators = RegExp(r'[\s._]+$');

/// A codec number after a spaced `H`: `265`, `264-GROUP`.
final _codecNumber = RegExp(r'^26[45](-.+)?$', caseSensitive: false);

/// A single digit token: the `1` of a spaced `DDP5 1`.
final _singleDigit = RegExp(r'^\d$');

/// `DDP` followed by one digit: the `DDP5` of a spaced `DDP5 1`.
final _ddpDigit = RegExp(r'^ddp\d$');

/// `<digit>.<digit>`: `5.1`, the tail of a spaced `DDP 5.1`.
final _numberDotNumber = RegExp(r'^\d\.\d$');

/// An episode code: `S01E02`, `s5e12-3`.
final _episode = RegExp(r'^s\d{1,2}e\d{1,3}([-\.]\d+)?$', caseSensitive: false);

/// A frame-rate token: `60fps`.
final _fps = RegExp(r'^\d{2,3}fps$', caseSensitive: false);

/// A year token: `2025`.
final _year = RegExp(r'^(?:19|20)\d{2}$');

/// A bare number that could be a resolution's pixel count: `2160`.
final _bareResolution = RegExp(r'^\d{3,4}$');

/// Lowest pixel count a bare resolution token may carry.
const _bareResolutionMin = 720;

/// Highest pixel count a bare resolution token may carry.
const _bareResolutionMax = 4320;

/// An unknown letters-only final token, read as the release group tag.
final _groupTag = RegExp(r'^[A-Za-z]{1,8}$');

/// Technical tokens strong enough to carry a split on their own.
const _strongTokens = <String>{
  '2160p',
  '1080p',
  '720p',
  '480p',
  '4k',
  '8k',
  'web-dl',
  'webdl',
  'webrip',
  'bluray',
  'blu-ray',
  'bdrip',
  'brrip',
  'dvdrip',
  'hdrip',
  'remux',
  'h265',
  'h.265',
  'h264',
  'h.264',
  'x265',
  'x264',
  'hevc',
  'av1',
  'ddp5.1',
  'dd5.1',
};

/// Every technical token of a release name.
const _techTokens = <String>{
  '2160p',
  '1080p',
  '720p',
  '480p',
  '4k',
  '8k',
  'uhd',
  'fhd',
  'imax',
  'web-dl',
  'webdl',
  'webrip',
  'web',
  'bluray',
  'blu-ray',
  'bdrip',
  'brrip',
  'dvdrip',
  'hdrip',
  'hdtv',
  'pdtv',
  'remux',
  'atvp',
  'amzn',
  'nf',
  'hulu',
  'dsnp',
  'hmax',
  'max',
  'itunes',
  'h265',
  'h.265',
  'h264',
  'h.264',
  'x265',
  'x264',
  'hevc',
  'avc',
  'av1',
  'vp9',
  'ddp5.1',
  'dd5.1',
  'ddp5',
  'dd5',
  'ddp2.0',
  'ddp',
  'dd+',
  'dd',
  'eac3',
  'ac3',
  'aac',
  'dts',
  'dts-hd',
  'atmos',
  'truehd',
  'flac',
  'mp3',
  'opus',
  'dual',
  'hdr10+',
  'hdr10',
  'hdr',
  'dv',
  'dovi',
  '10bit',
  '8bit',
  '60fps',
  '30fps',
  '24fps',
  '120fps',
  'rife',
  'ai',
  'ita',
  'eng',
  'en',
  'multi-lang',
  'multilang',
  'multisub',
  'multi-sub',
  'proper',
  'repack',
  'rerip',
  'internal',
  'limited',
};

/// A letter in any script: what a primary that names something must keep.
final _hasLetter = RegExp(r'\p{L}', unicode: true);

/// A media file's extension at the end of a raw filename.
final _mediaExtension = RegExp(
  r'\.(?:mkv|mp4|m4v|avi|mov|webm|m2ts|ts|wmv|flv|mpg|mpeg)$',
  caseSensitive: false,
);

/// Whole minutes, rounded up, so a few seconds never read "0 min".
int wholeMinutes(Duration d) => (d.inSeconds / 60).ceil();

/// "13 min left", or null without a duration.
String? timeLeft(AppLocalizations l10n, LibraryVideo v) =>
    v.left == null ? null : l10n.minutesLeft(wholeMinutes(v.left!));

/// "Ollama · local": the provider's name and where it runs.
String providerLabel(
  AppLocalizations l10n,
  ({ProviderPreset preset, bool remote}) provider,
) {
  final name = providerPresetLabel(l10n, provider.preset);
  return provider.remote ? l10n.providerRemote(name) : l10n.providerLocal(name);
}
