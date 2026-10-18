import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// What one subtitle track is called in a menu: the language, the title and
/// the codec, whichever of them the file actually has.
String subtitleTrackLabel(SubtitleSource s) =>
    [s.lang, s.title, s.codec]
        .whereType<String>()
        .where((part) => part.isNotEmpty)
        .join(' · ');

/// What one audio track is called: language, title, codec and channels, or the
/// engine's own number when the file names none of them.
String audioTrackLabel(AppLocalizations l10n, PlayerTrack t) {
  final int? n = t.channels;
  final channels = switch (n) {
    null => null,
    1 => l10n.audioMono,
    2 => l10n.audioStereo,
    6 => l10n.audioFiveOne,
    8 => l10n.audioSevenOne,
    _ => l10n.channelsShort(n),
  };
  final parts = <String?>[t.language, t.title, t.codec, channels];
  final text = parts.whereType<String>().where((part) => part.isNotEmpty);
  return text.isEmpty ? l10n.trackLabel(t.id) : text.join(' · ');
}
