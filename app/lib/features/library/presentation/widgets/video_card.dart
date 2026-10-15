import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/gradient_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/presentation/library_labels.dart';

/// A video in the grid: its frame with its duration and progress, then its
/// title, what the learner knows of it, and its file. Lifts under the pointer.
class VideoCard extends StatefulWidget {
  const VideoCard({
    super.key,
    required this.video,
    required this.index,
    required this.onOpen,
    this.resuming = false,
  });

  final LibraryVideo video;

  /// Its place in the folder, which picks its placeholder frame.
  final int index;
  final VoidCallback onOpen;

  /// Whether it is the video the hero offers to resume.
  final bool resuming;

  @override
  State<VideoCard> createState() => _VideoCardState();
}

class _VideoCardState extends State<VideoCard> {
  bool hover = false;
  bool focus = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = widget.video;
    final lifted = hover || focus;
    final note = videoNote(l10n, v);
    final title = videoTitle(l10n, v);
    return Semantics(
      button: true,
      label: title,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (on) => setState(() => hover = on),
        onShowFocusHighlight: (on) => setState(() => focus = on),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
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
                    if (hover) ...const [
                      BoxShadow(
                        color: ColorManager.liftShadow,
                        offset: Offset(0, AppScale.s18),
                        blurRadius: AppScale.s40,
                      ),
                      BoxShadow(
                        color: ColorManager.thumbOutline,
                        spreadRadius: AppScale.s1,
                      ),
                    ],
                    if (focus && !hover)
                      const BoxShadow(
                        color: ColorManager.accentSoft,
                        spreadRadius: AppScale.s2,
                      ),
                  ],
                ),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadii.thumb),
                    child: _Frame(
                      video: v,
                      index: widget.index,
                      resuming: widget.resuming,
                      lifted: lifted,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppScale.s12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppScale.s2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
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
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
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
                          if (v.knownPercent != null)
                            Text(
                              l10n.knownPercent(v.knownPercent!),
                              style: AppTextStyles.semiBold(
                                size: AppFontSize.s14,
                                color: ColorManager.translation,
                              ),
                            ),
                          if (note != null)
                            Text(
                              note,
                              style: AppTextStyles.mutedAt(AppFontSize.s14),
                            ),
                        ],
                      ),
                    const SizedBox(height: AppScale.s4),
                    Text(
                      v.file,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.sized(
                        AppFontSize.s13,
                        color: ColorManager.fileName,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
        DecoratedBox(
          decoration: BoxDecoration(
            color: ColorManager.thumbBase,
            gradient: LibraryGradients.frame(index),
          ),
        ),
        // The desktop's still, over the placeholder that shows when it has none.
        if (v.thumbnail != null)
          Image.file(
            File(v.thumbnail!),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        if (resuming) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.thumb),
              border: Border.all(
                color: ColorManager.accentSoft,
                width: AppScale.s2,
              ),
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
                l10n.continueTag,
                style: AppTextStyles.semiBold(
                  size: AppFontSize.s12,
                  color: ColorManager.white,
                ),
              ),
            ),
          ),
        ],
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
        AnimatedOpacity(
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
                child: const Icon(
                  AppIcons.play,
                  size: AppScale.s30,
                  color: ColorManager.onWhite,
                ),
              ),
            ),
          ),
        ),
        if (duration != null)
          PositionedDirectional(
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
              child: Text(
                clock(duration),
                style: AppTextStyles.readout(
                  size: AppFontSize.s12,
                  color: ColorManager.white,
                ).copyWith(fontWeight: FontWeightManager.semiBold),
              ),
            ),
          ),
        if (done || progress != null)
          PositionedDirectional(
            start: 0,
            bottom: 0,
            end: 0,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: done ? 1 : progress!.clamp(0, 1),
                child: Container(
                  height: AppScale.s4,
                  color: done ? ColorManager.watchedBar : ColorManager.progress,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
