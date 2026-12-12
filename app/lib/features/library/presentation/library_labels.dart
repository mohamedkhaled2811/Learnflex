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
/// them. The split is made only when the trailing run is confident — two or
/// more technical tokens, or one strong one (a resolution or a codec) — and
/// something containing a letter stays in front of it. Otherwise the whole
/// title is primary and secondary is null. A trailing media extension is
/// dropped first, so a raw filename splits like the title stored for it.
({String primary, String? secondary}) splitVideoTitle(String title) {
  final trimmed = title.trim().replaceAll(_mediaExtension, '');
  var rest = trimmed;
  final stripped = <String>[];
  var singleIsStrong = false;
  while (rest.isNotEmpty) {
    final match = _trailingTechnical.firstMatch(rest);
    if (match == null) break;
    singleIsStrong = _strongTechnical.hasMatch(match.group(1)!);
    stripped.insert(0, '${match.group(1)}${match.group(2) ?? ''}');
    rest = rest.substring(0, match.start);
  }
  final primary = rest.trim();
  final confident =
      stripped.isNotEmpty &&
      primary.isNotEmpty &&
      _hasLetter.hasMatch(primary) &&
      (stripped.length > 1 || singleIsStrong);
  if (!confident) return (primary: trimmed, secondary: null);
  return (primary: primary, secondary: stripped.join(' '));
}

/// One technical token of a release name, dotted internals included
/// (`DDP5.1`, `H.265`). Long forms come before the short ones they contain,
/// so `WEB-DL` is never read as `WEB` plus a group suffix.
const _technicalToken =
    r'(?:\d{3,4}[pi]|\d{3,4}x\d{3,4}|(?:19|20)\d{2}|4k|8k|uhd|fhd'
    r'|web-dl|webdl|webrip|web|bluray|blu-ray|bdrip|brrip|dvdrip|hdrip|hdtv|pdtv|remux'
    r'|amzn|nf|hulu|dsnp'
    r'|h\.?26[45]|x\.?26[45]|hevc|avc|av1|vp9'
    r'|ddp5\.1|dd5\.1|ddp|dd\+|eac3|ac3|aac|dts(?:-hd)?|atmos|truehd|flac|mp3|opus'
    r'|\d\.\d|hdr10\+|hdr10|hdr|dv|10bit|8bit'
    r'|proper|repack|rerip|internal|limited)';

/// A technical token at the end of a title, with the release group still
/// attached to it (`H.265-GROUP`). The token must follow a separator or
/// start the title, so a hyphen inside a word (`Spider-Man`) never starts
/// a group suffix of its own.
final _trailingTechnical = RegExp(
  r'(?:^|[.\s]+)(' + _technicalToken + r')(-[A-Za-z0-9]+)?$',
  caseSensitive: false,
);

/// A technical token strong enough to carry a split on its own.
final _strongTechnical = RegExp(
  r'^(?:\d{3,4}[pi]|\d{3,4}x\d{3,4}|4k|8k|web-dl|webdl|webrip|bluray|'
  r'blu-ray|bdrip|brrip|dvdrip|hdrip|remux|h\.?26[45]|x\.?26[45]|hevc|av1|'
  r'ddp5\.1|dd5\.1)$',
  caseSensitive: false,
);

/// A letter in any script: what a primary that names something must keep.
final _hasLetter = RegExp(r'\p{L}', unicode: true);

/// A media file's extension at the end of a raw filename.
final _mediaExtension = RegExp(
  r'\.(?:mkv|mp4|m4v|avi|mov|webm|m2ts|ts|wmv|flv)$',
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
