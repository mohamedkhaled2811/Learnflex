import 'dart:io';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/gradient_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/shadows_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/input/shortcuts_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/presentation/library_labels.dart';

/// A card in the grid: a 16:9 frame over the lines that describe it. Lifts
/// under the pointer and opens on a tap, Enter or Space.
class LibraryTile extends StatefulWidget {
  const LibraryTile({
    super.key,
    required this.label,
    required this.onOpen,
    required this.frame,
    required this.details,
  });

  /// What a screen reader names it.
  final String label;
  final VoidCallback onOpen;

  /// The frame's content, given whether the card is lifted.
  final Widget Function(bool lifted) frame;

  /// The lines under the frame.
  final Widget details;

  @override
  State<LibraryTile> createState() => _LibraryTileState();
}

class _LibraryTileState extends State<LibraryTile> {
  bool hover = false;
  bool focus = false;

  @override
  Widget build(BuildContext context) {
    final lifted = hover || focus;
    return Semantics(
      button: true,
      label: widget.label,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (on) => setState(() => hover = on),
        onShowFocusHighlight: (on) => setState(() => focus = on),
        shortcuts: const {
          SingleActivator(AppKeys.openCard): ActivateIntent(),
          SingleActivator(AppKeys.openCardAlt): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onOpen(),
          ),
        },
        child: GestureDetector(
          onTap: widget.onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: AppMotion.quick,
                curve: Curves.ease,
                transform: Matrix4.translationValues(
                  0,
                  lifted ? -LibrarySize.lift : 0,
                  0,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.thumb),
                  boxShadow: [
                    if (hover) AppShadows.lift,
                    if (hover) AppShadows.liftOutline,
                    if (focus && !hover) AppShadows.focusRing,
                  ],
                ),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: widget.frame(lifted),
                ),
              ),
              const SizedBox(height: AppScale.s12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppScale.s2),
                child: widget.details,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A video in the grid: its frame with its duration and progress, then its
/// title, what the learner knows of it, and its file.
class VideoCard extends StatelessWidget {
  const VideoCard({
    super.key,
    required this.video,
    required this.index,
    required this.onOpen,
    this.resuming = false,
  });

  /// A title long enough for two lines, then ellipsis.
  static const titleMaxLines = 2;

  final LibraryVideo video;

  /// Its place in the library, which picks its placeholder frame.
  final int index;
  final VoidCallback onOpen;

  /// Whether it is the video the hero offers to resume.
  final bool resuming;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = video;
    final note = videoNote(l10n, v);
    final title = videoTitle(l10n, v);
    return LibraryTile(
      label: title,
      onOpen: onOpen,
      frame: (lifted) => ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.thumb),
        child: _Frame(
          video: v,
          index: index,
          resuming: resuming,
          lifted: lifted,
        ),
      ),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: titleMaxLines,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.semiBold(
              size: AppFontSize.s17,
              color: ColorManager.white,
            ),
          ),
          const SizedBox(height: AppScale.s4),
          if (!v.hasSubtitles)
            Wrap(
              spacing: AppScale.s10,
              runSpacing: AppScale.s4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppScale.s10,
                    vertical: AppScale.s2,
                  ),
                  decoration: BoxDecoration(
                    color: ColorManager.expression,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Text(
                    l10n.noSubtitleFile,
                    style: AppTextStyles.semiBold(
                      size: AppFontSize.s12,
                      color: ColorManager.onExpression,
                    ),
                  ),
                ),
                Text(
                  l10n.addSubtitleHint,
                  style: AppTextStyles.mutedAt(AppFontSize.s14),
                ),
              ],
            )
          else if (v.knownPercent != null || note != null)
            Wrap(
              spacing: AppScale.s10,
              runSpacing: AppScale.s4,
              children: [
                if (v.knownPercent != null) KnownLine(percent: v.knownPercent!),
                if (note != null)
                  Text(note, style: AppTextStyles.mutedAt(AppFontSize.s14)),
              ],
            ),
          const SizedBox(height: AppScale.s4),
          FileLine(v.file),
        ],
      ),
    );
  }
}

/// "86% known", in the translation colour.
class KnownLine extends StatelessWidget {
  const KnownLine({super.key, required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) => Text(
    context.l10n.knownPercent(percent),
    style: AppTextStyles.semiBold(
      size: AppFontSize.s14,
      color: ColorManager.translation,
    ),
  );
}

/// The card's last line, small and dim: a file's name, or where a folder is.
class FileLine extends StatelessWidget {
  const FileLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    overflow: TextOverflow.ellipsis,
    style: AppTextStyles.sized(AppFontSize.s13, color: ColorManager.fileName),
  );
}

/// The readout in the frame's bottom corner: a duration, a count.
class FrameBadge extends StatelessWidget {
  const FrameBadge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => PositionedDirectional(
    end: AppScale.s10,
    bottom: AppScale.s12,
    child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppScale.s7,
        vertical: AppScale.s2,
      ),
      decoration: BoxDecoration(
        color: ColorManager.thumbBadge,
        borderRadius: BorderRadius.circular(AppRadii.level),
      ),
      child: DefaultTextStyle.merge(
        style: AppTextStyles.readout(
          size: AppFontSize.s12,
          color: ColorManager.white,
        ).copyWith(fontWeight: FontWeightManager.semiBold),
        child: IconTheme.merge(
          data: const IconThemeData(
            size: AppScale.s14,
            color: ColorManager.white,
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// The bar along the frame's bottom edge: full in the watched colour when
/// [done], else [fraction] of it in the progress colour.
class FrameProgress extends StatelessWidget {
  const FrameProgress({super.key, required this.fraction, this.done = false});

  final double fraction;
  final bool done;

  @override
  Widget build(BuildContext context) => PositionedDirectional(
    start: 0,
    bottom: 0,
    end: 0,
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: done ? 1 : fraction.clamp(0, 1),
        child: Container(
          height: AppScale.s4,
          color: done ? ColorManager.watchedBar : ColorManager.progress,
        ),
      ),
    ),
  );
}

/// The disc over a lifted frame, its [icon] saying what a click does.
class FrameHover extends StatelessWidget {
  const FrameHover({super.key, required this.lifted, required this.icon});

  final bool lifted;
  final IconData icon;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: lifted ? 1 : 0,
    duration: AppMotion.quick,
    child: ColoredBox(
      color: ColorManager.thumbHover,
      child: Center(
        child: Container(
          width: LibrarySize.playDisc,
          height: LibrarySize.playDisc,
          decoration: const BoxDecoration(
            color: ColorManager.playDisc,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: AppScale.s30, color: ColorManager.onWhite),
        ),
      ),
    ),
  );
}

/// The ring and "Continue" tag on the frame holding the video the hero
/// resumes.
class ContinueMark extends StatelessWidget {
  const ContinueMark({super.key});

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.thumb),
          border: AppBorders.ring,
        ),
      ),
      PositionedDirectional(
        top: AppScale.s10,
        start: AppScale.s10,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppScale.s10,
            vertical: AppScale.s3,
          ),
          decoration: BoxDecoration(
            color: ColorManager.accent,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            context.l10n.continueTag,
            style: AppTextStyles.semiBold(
              size: AppFontSize.s12,
              color: ColorManager.white,
            ),
          ),
        ),
      ),
    ],
  );
}

/// A still for a frame: the placeholder glow picked by [index], and over it
/// the desktop's [thumbnail] when there is one.
class FrameStill extends StatelessWidget {
  const FrameStill({super.key, required this.index, this.thumbnail});

  final int index;
  final String? thumbnail;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: ColorManager.thumbBase,
          gradient: LibraryGradients.frame(index),
        ),
      ),
      if (thumbnail != null)
        Image.file(
          File(thumbnail!),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
    ],
  );
}

/// The thumbnail: a placeholder frame and what sits on it.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.video,
    required this.index,
    required this.resuming,
    required this.lifted,
  });

  final LibraryVideo video;
  final int index;
  final bool resuming;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = video;
    final duration = v.duration;
    final done = v.status == VideoStatus.watched;
    final progress = v.status == VideoStatus.inProgress && duration != null
        ? v.position.inMilliseconds / duration.inMilliseconds
        : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        FrameStill(index: index, thumbnail: v.thumbnail),
        if (resuming) const ContinueMark(),
        if (done)
          PositionedDirectional(
            top: AppScale.s10,
            end: AppScale.s10,
            child: Tooltip(
              message: l10n.watched,
              child: Container(
                width: LibrarySize.tick,
                height: LibrarySize.tick,
                decoration: const BoxDecoration(
                  color: ColorManager.thumbTick,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  AppIcons.checkRounded,
                  size: AppScale.s16,
                  color: ColorManager.white,
                  semanticLabel: l10n.watched,
                ),
              ),
            ),
          ),
        FrameHover(lifted: lifted, icon: AppIcons.play),
        if (duration != null) FrameBadge(child: Text(clock(duration))),
        if (done || progress != null)
          FrameProgress(fraction: progress ?? 1, done: done),
      ],
    );
  }
}
