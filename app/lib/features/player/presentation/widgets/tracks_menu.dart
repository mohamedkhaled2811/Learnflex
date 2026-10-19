import 'dart:async';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

/// Audio tracks (switched in the engine) and subtitle sources (found by the sidecar,
/// drawn by the app's own overlay) in one menu, with the second line under them.
class TracksMenu extends StatelessWidget {
  const TracksMenu({
    super.key,
    required this.player,
    required this.sources,
    required this.source,
    required this.onSource,
    required this.onLoadFile,
    required this.onSpeech,
    required this.nativeSource,
    required this.onNative,
  });

  final VideoPlayerRepository player;
  final List<SubtitleSource> sources;
  final SubtitleSource? source;
  final ValueChanged<SubtitleSource?> onSource;
  final VoidCallback onLoadFile;
  final VoidCallback? onSpeech;
  final SubtitleSource? nativeSource;
  final ValueChanged<SubtitleSource?> onNative;

  static String _sourceLabel(SubtitleSource s) => [
    s.lang,
    s.title,
    s.codec,
  ].whereType<String>().where((p) => p.isNotEmpty).join(' · ');

  static String _label(AppLocalizations l10n, PlayerTrack t) {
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
    final text = parts.whereType<String>().where((p) => p.isNotEmpty);
    return text.isEmpty ? l10n.trackLabel(t.id) : text.join(' · ');
  }

  static PopupMenuEntry<Object> _header(String text) => PopupMenuItem(
    enabled: false,
    height: AppScale.s32,
    child: Text(text, style: AppTextStyles.muted),
  );

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      box.localToGlobal(Offset.zero, ancestor: overlay) & box.size,
      Offset.zero & overlay.size,
    );
    // The engine reports `auto` until a track is set by hand, so the menu asks
    // which one is really playing.
    final playing = await player.playingAudioTrackId();
    if (!context.mounted) return;
    final picked = await showMenu<Object>(
      context: context,
      position: position,
      items: _items(context, playing),
    );
    switch (picked) {
      case PlayerTrack t:
        unawaited(player.selectAudioTrack(t));
      case 'off':
        onSource(null);
      case ('native', final SubtitleSource? s):
        onNative(s);
      case 'file':
        onLoadFile();
      case 'speech':
        onSpeech?.call();
      case SubtitleSource s:
        onSource(s);
    }
  }

  @override
  Widget build(BuildContext context) => CtlButton(
    label: context.l10n.audioSubtitles,
    onPressed: () => _open(context),
    child: const Icon(AppIcons.subtitles, size: AppSize.controlIconSmall),
  );

  List<PopupMenuEntry<Object>> _items(BuildContext context, String? playing) {
    final audio = player.now.audioTracks;
    return [
      _header(context.l10n.audio),
      if (audio.isEmpty) _header(context.l10n.noAudioTracks),
      for (final t in audio)
        CheckedPopupMenuItem(
          value: t,
          checked: t.id == playing,
          child: Text(_label(context.l10n, t)),
        ),
      const PopupMenuDivider(),
      _header(context.l10n.subtitles),
      CheckedPopupMenuItem(
        value: 'off',
        checked: source == null,
        child: Text(context.l10n.off),
      ),
      for (final s in sources)
        CheckedPopupMenuItem(
          value: s,
          enabled: !s.isImageBased,
          checked: s == source,
          child: Text(
            s.isImageBased
                ? context.l10n.imageSubtitleTrack(_sourceLabel(s))
                : _sourceLabel(s),
          ),
        ),
      PopupMenuItem(value: 'file', child: Text(context.l10n.loadSubtitleFile)),
      PopupMenuItem(
        value: 'speech',
        enabled: onSpeech != null,
        child: Text(context.l10n.makeSubtitles),
      ),
      const PopupMenuDivider(),
      _header(context.l10n.secondLine),
      CheckedPopupMenuItem(
        value: ('native', null),
        checked: nativeSource == null,
        child: Text(context.l10n.off),
      ),
      for (final s in sources.where((s) => !s.isImageBased))
        CheckedPopupMenuItem(
          value: ('native', s),
          checked: s == nativeSource,
          child: Text(_sourceLabel(s)),
        ),
    ];
  }
}
