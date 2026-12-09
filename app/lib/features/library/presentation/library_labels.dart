import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/presentation/settings_labels.dart';

/// The file's name without its extension, as it is: a video is never
/// renamed, so an `S01E04` file reads `S01E04`, not a bare episode number
/// another show's fourth episode would share.
String videoTitle(LibraryVideo v) => v.title;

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
