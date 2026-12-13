import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';
import 'package:learnflex/features/library/presentation/library_labels.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';
import 'package:learnflex/features/library/presentation/widgets/hover_preview_frame.dart';
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';

/// A folder in the grid: a row that names it, then its videos side by side,
/// each ready to play.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.folder,
    required this.index,
    required this.filter,
    required this.onOpen,
    required this.onPlay,
    this.resume,
    this.createPreviewPlayback,
  });

  final VideoFolder folder;

  /// Its first video's place in the library, which picks each still's
  /// placeholder glow.
  final int index;

  /// Which of its videos the row keeps.
  final LibraryFilter filter;

  /// Opens the folder itself, for the videos past the row and its subfolders.
  final VoidCallback onOpen;

  /// Plays one of the videos the row shows.
  final ValueChanged<LibraryVideo> onPlay;

  /// The path of the video the hero offers to resume, ringed where it sits.
  final String? resume;

  /// Builds the muted engine for a hover snippet; null keeps the stills.
  final HeroPreviewPlayback Function()? createPreviewPlayback;

  @override
  Widget build(BuildContext context) {
    final videos = [
      for (final v in folder.videos)
        if (LibraryState.matches(v, filter)) v,
    ];
    return Material(
      color: ColorManager.menuSurface,
      clipBehavior: Clip.antiAlias,
      shape: AppBorders.card,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppRadii.notice),
        child: Padding(
          padding: const EdgeInsets.all(AppScale.s14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(folder: folder),
              if (videos.isNotEmpty) ...[
                const SizedBox(height: AppScale.s12),
                _Videos(
                  videos: videos,
                  index: index,
                  resume: resume,
                  onPlay: onPlay,
                  createPreviewPlayback: createPreviewPlayback,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The folder's own row: its name and the way into it.
class _Header extends StatelessWidget {
  const _Header({required this.folder});

  final VideoFolder folder;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final total = folder.videos.length;
    return Semantics(
      button: true,
      label: l10n.folderCard(folder.name, total),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppScale.s2),
        child: Row(
          children: [
            const Icon(
              AppIcons.folder,
              size: AppSize.controlIconSmall,
              color: ColorManager.muted,
            ),
            const SizedBox(width: AppScale.s8),
            Expanded(
              child: Text(
                folder.name,
                maxLines: VideoCard.titleMaxLines,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.semiBold(
                  size: AppFontSize.s17,
                  color: ColorManager.white,
                ),
              ),
            ),
            const SizedBox(width: AppScale.s10),
            const Icon(
              AppIcons.forward,
              size: AppScale.s16,
              color: ColorManager.muted,
            ),
          ],
        ),
      ),
    );
  }
}

/// The folder's videos as one row: as many as fit, then a tile with how many
/// more it holds. A video the card has room to show at a card's size is drawn
/// like one; a smaller one carries the same two-tier title under its still,
/// so the row can stay dense without crowding the picture.
class _Videos extends StatelessWidget {
  const _Videos({
    required this.videos,
    required this.index,
    required this.resume,
    required this.onPlay,
    this.createPreviewPlayback,
  });

  final List<LibraryVideo> videos;
  final int index;
  final String? resume;
  final ValueChanged<LibraryVideo> onPlay;

  /// Builds the muted engine for a hover snippet; null keeps the stills.
  final HeroPreviewPlayback Function()? createPreviewPlayback;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const target = LibrarySize.folderChip;
      const widest = LibrarySize.folderChipMax;
      const gap = LibrarySize.folderChipGap;
      final fit = math.max(((box.maxWidth + gap) / (target + gap)).floor(), 2);
      final fits = videos.length <= fit;
      final shown = fits ? videos.length : fit - 1;
      final count = fits ? shown : shown + 1;
      final width = math.min(
        (box.maxWidth - gap * (count - 1)) / count,
        widest,
      );
      final filled = width * count + gap * (count - 1) >= box.maxWidth;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: filled
            ? MainAxisAlignment.start
            : MainAxisAlignment.spaceEvenly,
        children: [
          for (final (i, v) in videos.take(shown).indexed) ...[
            if (i > 0) const SizedBox(width: gap),
            SizedBox(
              width: width,
              child: fits
                  ? VideoCard(
                      video: v,
                      index: index + i,
                      resuming: v.path == resume,
                      onOpen: () => onPlay(v),
                      createPreviewPlayback: createPreviewPlayback,
                    )
                  : _VideoChip(
                      video: v,
                      index: index + i,
                      resuming: v.path == resume,
                      onPlay: () => onPlay(v),
                      createPreviewPlayback: createPreviewPlayback,
                    ),
            ),
          ],
          if (!fits) ...[
            const SizedBox(width: gap),
            SizedBox(
              width: width,
              child: _MoreChip(rest: videos.length - shown),
            ),
          ],
        ],
      );
    },
  );
}

/// The last tile of a folder's row: how many videos the card leaves out, and
/// the way into the folder that holds them.
class _MoreChip extends StatelessWidget {
  const _MoreChip({required this.rest});

  final int rest;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shape = BorderRadius.circular(AppRadii.notice);
    return Semantics(
      button: true,
      label: l10n.moreVideos(rest),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: LibrarySize.frameAspect,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ColorManager.fill,
                borderRadius: shape,
                border: AppBorders.glass,
              ),
              child: Center(
                child: Text(
                  l10n.moreVideosCount(rest),
                  style: AppTextStyles.semiBold(
                    size: AppFontSize.s28,
                    color: ColorManager.text,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppScale.s6),
          Text(
            l10n.moreVideosLabel,
            maxLines: VideoCard.titleMaxLines,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.regular(
              size: AppFontSize.s13,
              color: ColorManager.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// One video in the folder's row: its still, its length, what was watched of
/// it, and its title under it.
class _VideoChip extends StatelessWidget {
  const _VideoChip({
    required this.video,
    required this.index,
    required this.resuming,
    required this.onPlay,
    this.createPreviewPlayback,
  });

  final LibraryVideo video;
  final int index;
  final bool resuming;
  final VoidCallback onPlay;

  /// Builds the muted engine for a hover snippet; null keeps the still.
  final HeroPreviewPlayback Function()? createPreviewPlayback;

  @override
  Widget build(BuildContext context) {
    final v = video;
    final duration = v.duration;
    final done = v.status == VideoStatus.watched;
    final progress = v.status == VideoStatus.inProgress && duration != null
        ? v.position.inMilliseconds / duration.inMilliseconds
        : null;
    final title = videoTitle(v);
    final parts = splitVideoTitle(title);
    final shape = BorderRadius.circular(AppRadii.notice);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Semantics(
        button: true,
        label: title,
        child: InkWell(
          onTap: onPlay,
          borderRadius: shape,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: LibrarySize.frameAspect,
                child: ClipRRect(
                  borderRadius: shape,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      HoverPreviewFrame(
                        path: v.path,
                        position: v.position,
                        duration: v.duration,
                        createPlayback: createPreviewPlayback,
                        child: FrameStill(index: index, thumbnail: v.thumbnail),
                      ),
                      if (resuming)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: shape,
                            border: AppBorders.ring,
                          ),
                        ),
                      if (done || progress != null)
                        FrameProgress(fraction: progress ?? 1, done: done),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppScale.s6),
              Tooltip(
                message: title,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: CardTitle(
                        primary: parts.primary,
                        secondary: parts.secondary,
                        primarySize: AppFontSize.s13,
                        secondarySize: AppFontSize.s12,
                      ),
                    ),
                    if (duration != null) ...[
                      const SizedBox(width: AppScale.s8),
                      Text(
                        clock(duration),
                        style: AppTextStyles.mutedAt(AppFontSize.s12),
                      ),
                    ],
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
