import 'package:flutter/material.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/player/domain/entities/media_probe.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_state.dart';

/// Why a file will not play, with what ffprobe can tell about it (container,
/// codecs, sizes) under the engine's own words.
class PlaybackErrorView extends StatelessWidget {
  const PlaybackErrorView({
    super.key,
    required this.error,
    required this.probe,
    required this.onOpenOther,
    required this.onDismiss,
  });

  final PlaybackError error;
  final MediaProbe? probe;
  final VoidCallback onOpenOther;
  final VoidCallback onDismiss;

  /// An ffprobe error can be long; show four lines and ellipsis the rest.
  static const _errorMaxLines = 4;

  static String _stream(AppLocalizations l10n, ProbeStream s) {
    final w = s.width, h = s.height, ch = s.channels;
    return [
      '#${s.index} ${s.type}',
      [s.codec, if (s.profile != null) '(${s.profile})'].join(' '),
      if (w != null && h != null) '$w×$h',
      s.pixelFormat,
      if (ch != null) l10n.channelsShort(ch),
      s.language,
    ].whereType<String>().join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    const muted = AppTextStyles.muted;
    final p = probe;
    final streams = p?.streams;
    // The engine's own words, or the watchdog's line about a stopped picture.
    final message = switch (error) {
      EngineError(:final message) => message,
      StuckError(:final at) => context.l10n.playbackStuck(clock(at)),
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
      child: GlassPanel(
        padding: const EdgeInsets.all(AppScale.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.cantPlayFile,
              style: AppTextStyles.semiBold(size: AppFontSize.s20),
            ),
            const SizedBox(height: AppScale.s6),
            Text(message, style: muted),
            const SizedBox(height: AppScale.s16),
            if (p == null)
              Text(context.l10n.readingFile, style: muted)
            else ...[
              if (p.container case final container?)
                Text(context.l10n.containerLabel(container)),
              for (final s in streams ?? const [])
                Text(_stream(context.l10n, s)),
              if (p.error != null) ...[
                const SizedBox(height: AppScale.s8),
                Text(
                  context.l10n.ffprobeLabel(p.error!),
                  style: muted,
                  maxLines: _errorMaxLines,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
            const SizedBox(height: AppScale.s20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: onDismiss,
                  child: Text(context.l10n.keepWatching),
                ),
                const SizedBox(width: AppScale.s8),
                FilledButton(
                  onPressed: onOpenOther,
                  child: Text(context.l10n.openAnotherFile),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
