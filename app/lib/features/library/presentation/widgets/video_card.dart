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

/// A card in the grid: a 16:9 frame with what sits [below] it. Lifts under
/// the pointer and opens on a tap, Enter or Space.
class LibraryTile extends StatefulWidget {
  const LibraryTile({
    super.key,
    required this.label,
    required this.onOpen,
    required this.frame,
    this.below,
  });

  /// What a screen reader names it.
  final String label;
  final VoidCallback onOpen;

  /// The frame's content, given whether the card is lifted.
  final Widget Function(bool lifted) frame;

  /// Under the frame: the card's title block, when it has one.
  final Widget? below;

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
                  aspectRatio: LibrarySize.frameAspect,
                  child: widget.frame(lifted),
                ),
              ),
              if (widget.below != null) ...[
                const SizedBox(height: AppScale.s8),
                widget.below!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A video in the grid: its frame, its title under it in two tiers, its
/// duration and its progress.
class VideoCard extends StatelessWidget {
  const VideoCard({
    super.key,
    required this.video,
    required this.index,
    required this.onOpen,
    this.resuming = false,
  });

  /// How many lines a title takes before it ends in an ellipsis.
  static const titleMaxLines = 2;

  final LibraryVideo video;

  /// Its place in the library, which picks its placeholder frame.
  final int index;
  final VoidCallback onOpen;

  /// Whether it is the video the hero offers to resume.
  final bool resuming;

  @override
  Widget build(BuildContext context) {
    final v = video;
    final title = videoTitle(v);
    final parts = splitVideoTitle(title);
    return LibraryTile(
      label: title,
      onOpen: onOpen,
      below: Tooltip(
        message: title,
        child: CardTitle(
          primary: parts.primary,
          secondary: parts.secondary,
          primarySize: AppFontSize.s15,
          secondarySize: AppFontSize.s12_5,
        ),
      ),
      frame: (lifted) => ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.thumb),
        child: _Frame(
          video: v,
          index: index,
          resuming: resuming,
          lifted: lifted,
        ),
      ),
    );
  }
}

/// A card's title under its frame: the episode-identifying [primary] in
/// semibold, and the technical tokens of [splitVideoTitle] under it in
/// smaller muted text, when the title split confidently.
class CardTitle extends StatelessWidget {
  const CardTitle({
    super.key,
    required this.primary,
    this.secondary,
    required this.primarySize,
    required this.secondarySize,
  });

  /// How many lines the technical tokens take before the ellipsis.
  static const _secondaryMaxLines = 1;

  final String primary;
  final String? secondary;
  final double primarySize;
  final double secondarySize;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        primary,
        maxLines: VideoCard.titleMaxLines,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.semiBold(
          size: primarySize,
          color: ColorManager.text,
        ),
      ),
      if (secondary != null) ...[
        const SizedBox(height: AppScale.s2),
        Text(
          secondary!,
          maxLines: _secondaryMaxLines,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.mutedAt(secondarySize),
        ),
      ],
    ],
  );
}

/// The readout in a frame's corner: a duration, a count.
class FrameBadge extends StatelessWidget {
  const FrameBadge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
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

/// The accent tag that marks the video the hero would resume.
class ContinueTag extends StatelessWidget {
  const ContinueTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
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
      const PositionedDirectional(
        top: AppScale.s10,
        start: AppScale.s10,
        child: ContinueTag(),
      ),
    ],
  );
}

/// A still for a frame: the placeholder glow picked by [index], and over it
/// the video's own [thumbnail] when the sidecar took one.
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
        if (done && !resuming)
          PositionedDirectional(
            top: AppScale.s10,
            start: AppScale.s10,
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
        if (duration != null)
          PositionedDirectional(
            top: AppScale.s10,
            end: AppScale.s10,
            child: FrameBadge(child: Text(clock(duration))),
          ),
        if (done || progress != null)
          FrameProgress(fraction: progress ?? 1, done: done),
      ],
    );
  }
}
