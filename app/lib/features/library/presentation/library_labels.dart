import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/presentation/settings_labels.dart';

/// "Episode 4" for an `S01E04` file, else the file's name.
String videoTitle(AppLocalizations l10n, LibraryVideo v) =>
    v.episode == null ? v.title : l10n.episodeN(v.episode!);

/// Whole minutes, rounded up, so a few seconds never read "0 min".
int wholeMinutes(Duration d) => (d.inSeconds / 60).ceil();

/// "13 min left", or null without a duration.
String? timeLeft(AppLocalizations l10n, LibraryVideo v) =>
    v.left == null ? null : l10n.minutesLeft(wholeMinutes(v.left!));

/// The line under a video's title: words saved, time left or new words.
String? videoNote(AppLocalizations l10n, LibraryVideo v) => switch (v.status) {
  VideoStatus.watched => l10n.wordsSavedCount(v.savedWords),
  VideoStatus.inProgress => timeLeft(l10n, v),
  VideoStatus.unwatched =>
    v.newWords == null ? null : l10n.newWordsCount(v.newWords!),
};

/// "Ollama · local": the provider's name and where it runs.
String providerLabel(
  AppLocalizations l10n,
  ({ProviderPreset preset, bool remote}) provider,
) {
  final name = providerPresetLabel(l10n, provider.preset);
  return provider.remote ? l10n.providerRemote(name) : l10n.providerLocal(name);
}
