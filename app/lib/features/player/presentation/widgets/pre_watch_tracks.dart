import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/domain/usecases/pick_default_audio_track.dart';
import 'package:learnflex/features/player/presentation/widgets/track_labels.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// The track choices the pre-watch screen asks about: a film with more than one
/// subtitle track or more than one audio track is picked before it starts, from
/// the same two lists the tracks menu offers while it plays.
///
/// Draws nothing when there is nothing to choose — one line of subtitles and
/// one track of sound, or nothing discovered yet.
class PreWatchTracks extends StatelessWidget {
  const PreWatchTracks({
    super.key,
    required this.player,
    required this.sources,
    required this.source,
    required this.onSource,
    required this.targetLang,
    required this.nativeLang,
  });

  final VideoPlayerRepository player;

  /// Every subtitle track the sidecar found for the open file.
  final List<SubtitleSource> sources;

  /// The line that is on screen now, or none at all.
  final SubtitleSource? source;

  final ValueChanged<SubtitleSource> onSource;
  final String targetLang;
  final String nativeLang;

  @override
  Widget build(BuildContext context) {
    // The engine only knows its track list once the file is loaded, which can
    // happen after this screen is drawn, so the list is read from its stream.
    return StreamBuilder<PlaybackSnapshot>(
      stream: player.state,
      initialData: player.now,
      builder: (context, snapshot) {
        final audio = snapshot.data?.audioTracks ?? const <PlayerTrack>[];
        final hasSubtitles = sources.length > 1;
        final hasAudio = audio.length > 1;
        if (!hasSubtitles && !hasAudio) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppScale.s10),
            if (hasSubtitles)
              _TrackField(
                label: context.l10n.subtitles,
                child: _SubtitlePicker(
                  sources: sources,
                  source: source,
                  onSource: onSource,
                ),
              ),
            if (hasSubtitles && hasAudio) const SizedBox(height: AppScale.s8),
            if (hasAudio)
              _TrackField(
                label: context.l10n.audio,
                child: _AudioPicker(
                  player: player,
                  tracks: audio,
                  targetLang: targetLang,
                  nativeLang: nativeLang,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TrackField extends StatelessWidget {
  const _TrackField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: AppTextStyles.mutedAt(AppFontSize.s13)),
      const SizedBox(height: AppScale.s4),
      child,
    ],
  );
}

/// Which subtitle track the film starts with. A track the film does not have —
/// no line chosen at all — shows the label instead of a track, and an image
/// track (PGS, VobSub) is listed but cannot be picked.
class _SubtitlePicker extends StatelessWidget {
  const _SubtitlePicker({
    required this.sources,
    required this.source,
    required this.onSource,
  });

  final List<SubtitleSource> sources;
  final SubtitleSource? source;
  final ValueChanged<SubtitleSource> onSource;

  @override
  Widget build(BuildContext context) => DropdownButton<SubtitleSource>(
    value: sources.contains(source) ? source : null,
    isExpanded: true,
    hint: Text(context.l10n.chooseTrack),
    items: [
      for (final s in sources)
        DropdownMenuItem(
          value: s,
          enabled: !s.isImageBased,
          child: Text(
            s.isImageBased
                ? context.l10n.imageSubtitleTrack(subtitleTrackLabel(s))
                : subtitleTrackLabel(s),
          ),
        ),
    ],
    onChanged: (picked) {
      if (picked != null) onSource(picked);
    },
  );
}

/// Which audio track the film starts with: the engine's own pick until the
/// learner chooses another one.
class _AudioPicker extends StatefulWidget {
  const _AudioPicker({
    required this.player,
    required this.tracks,
    required this.targetLang,
    required this.nativeLang,
  });

  final VideoPlayerRepository player;
  final List<PlayerTrack> tracks;
  final String targetLang;
  final String nativeLang;

  @override
  State<_AudioPicker> createState() => _AudioPickerState();
}

class _AudioPickerState extends State<_AudioPicker> {
  /// The engine's pick, read once when this appears: it reports `auto` until a
  /// track has been set by hand.
  String? _engine;

  /// The learner's pick here, which stands until the film's tracks change.
  String? _picked;

  bool _autoSelectionAttempted = false;
  int _selectionRequest = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_applyDefault());
  }

  /// A new file under the same screen leaves no pick of the old one behind.
  @override
  void didUpdateWidget(covariant _AudioPicker old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.tracks, widget.tracks) ||
        old.targetLang != widget.targetLang ||
        old.nativeLang != widget.nativeLang) {
      ++_selectionRequest;
      setState(() {
        _picked = null;
        _engine = null;
        _autoSelectionAttempted = false;
      });
      unawaited(_applyDefault());
    }
  }

  Future<void> _applyDefault() async {
    if (_autoSelectionAttempted || widget.tracks.isEmpty) return;
    _autoSelectionAttempted = true;
    final request = ++_selectionRequest;
    final preferred = const PickDefaultAudioTrack()(
      widget.tracks,
      targetLang: widget.targetLang,
      nativeLang: widget.nativeLang,
    );
    if (preferred == null) return;
    final playing = await widget.player.playingAudioTrackId();
    if (!mounted || _picked != null || request != _selectionRequest) return;
    setState(() => _engine = preferred.id);
    if (playing != preferred.id) {
      unawaited(widget.player.selectAudioTrack(preferred));
    }
  }

  PlayerTrack? get _chosen {
    final id = _picked ?? _engine;
    if (id == null) return null;
    for (final track in widget.tracks) {
      if (track.id == id) return track;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => DropdownButton<PlayerTrack>(
    value: _chosen,
    isExpanded: true,
    hint: Text(context.l10n.chooseTrack),
    items: [
      for (final track in widget.tracks)
        DropdownMenuItem(
          value: track,
          child: Text(audioTrackLabel(context.l10n, track)),
        ),
    ],
    onChanged: (track) {
      if (track == null) return;
      setState(() => _picked = track.id);
      unawaited(widget.player.selectAudioTrack(track));
    },
  );
}
