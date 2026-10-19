import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';

/// Chooses the audio track that best matches the learner's language pair.
class PickDefaultAudioTrack {
  const PickDefaultAudioTrack();

  PlayerTrack? call(
    List<PlayerTrack> tracks, {
    required String targetLang,
    required String nativeLang,
  }) {
    final languages = <String>{
      ?Languages.normalize(targetLang),
      ?Languages.normalize(nativeLang),
    };
    for (final language in languages) {
      final matching = [
        for (final track in tracks)
          if (Languages.normalize(track.language) == language) track,
      ];
      if (matching.isNotEmpty) return _best(matching);
    }
    return _best(tracks);
  }

  PlayerTrack? _best(List<PlayerTrack> tracks) {
    if (tracks.isEmpty) return null;
    final ranked = tracks.indexed.toList()
      ..sort((a, b) {
        final left = _rank(a.$2);
        final right = _rank(b.$2);
        for (var i = 0; i < left.length; i++) {
          final compared = left[i].compareTo(right[i]);
          if (compared != 0) return compared;
        }
        return a.$1.compareTo(b.$1);
      });
    return ranked.first.$2;
  }

  List<int> _rank(PlayerTrack track) {
    final title = track.title?.toLowerCase() ?? '';
    final commentary = RegExp(r'\b(commentary|comment)\b').hasMatch(title);
    final descriptive = RegExp(
      r'\b(audio description|descriptive|visually impaired)\b',
    ).hasMatch(title);
    final original = RegExp(r'\boriginal\b').hasMatch(title);
    return [
      commentary ? 1 : 0,
      descriptive ? 1 : 0,
      original ? 0 : 1,
      track.isDefault ? 0 : 1,
      -(track.channels ?? 0),
    ];
  }
}
