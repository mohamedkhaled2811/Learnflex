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
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';

/// A folder in the grid: a row that names it and says how much of it was
/// watched, then its videos side by side, each ready to play.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.folder,
    required this.index,
    required this.filter,
    required this.onOpen,
    required this.onPlay,
    this.resume,
  });

  /// The width a still asks for in the folder's row, the widest it takes when
  /// the folder holds too few videos to fill it, and the gap between two.
  static const _chip = AppScale.s150;
  static const _chipMax = AppScale.s280;
  static const _chipGap = AppScale.s12;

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
      child: Padding(
        padding: const EdgeInsets.all(AppScale.s14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(folder: folder, onOpen: onOpen),
            if (videos.isNotEmpty) ...[
              const SizedBox(height: AppScale.s12),
              _Videos(
                videos: videos,
                index: index,
                resume: resume,
                onPlay: onPlay,
                onOpen: onOpen,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The folder's own row: its name, what was watched of it, and the way to the
/// videos the card leaves out.
class _Header extends StatelessWidget {
  const _Header({required this.folder, required this.onOpen});

  final VideoFolder folder;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final total = folder.videos.length;
    return Semantics(
      button: true,
      label: l10n.folderCard(folder.name, total),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppRadii.notice),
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
              Text(
                l10n.watchedOfTotal(folder.watched, total),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.mutedAt(AppFontSize.s13),
              ),
              const SizedBox(width: AppScale.s12),
              Text(
                l10n.openFolder,
                style: AppTextStyles.medium(
                  size: AppFontSize.s13,
                  color: ColorManager.text,
                ),
              ),
              const SizedBox(width: AppScale.s4),
              const Icon(
                AppIcons.forward,
                size: AppScale.s16,
                color: ColorManager.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The folder's videos as one row: as many as fit, then a tile with how many
/// more it holds. The row is centred when it cannot fill the card.
class _Videos extends StatelessWidget {
  const _Videos({
    required this.videos,
    required this.index,
    required this.resume,
    required this.onPlay,
    required this.onOpen,
  });

  final List<LibraryVideo> videos;
  final int index;
  final String? resume;
  final ValueChanged<LibraryVideo> onPlay;

  /// Opens the folder, where the videos the row leaves out sit.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const target = FolderCard._chip;
      const widest = FolderCard._chipMax;
      const gap = FolderCard._chipGap;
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
        mainAxisAlignment: filled
            ? MainAxisAlignment.start
            : MainAxisAlignment.center,
        children: [
          for (final (i, v) in videos.take(shown).indexed) ...[
            if (i > 0) const SizedBox(width: gap),
            SizedBox(
              width: width,
              child: _VideoChip(
                video: v,
                index: index + i,
                resuming: v.path == resume,
                onPlay: () => onPlay(v),
              ),
            ),
          ],
          if (!fits) ...[
            const SizedBox(width: gap),
            SizedBox(
              width: width,
              child: _MoreChip(rest: videos.length - shown, onOpen: onOpen),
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
  const _MoreChip({required this.rest, required this.onOpen});

  final int rest;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shape = BorderRadius.circular(AppRadii.notice);
    return Semantics(
      button: true,
      label: l10n.moreVideos(rest),
      child: InkWell(
        onTap: onOpen,
        borderRadius: shape,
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
                child: const Center(
                  child: Icon(
                    AppIcons.folder,
                    size: AppSize.controlIcon,
                    color: ColorManager.muted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppScale.s6),
            Text(
              l10n.moreVideos(rest),
              maxLines: VideoCard.titleMaxLines,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.regular(
                size: AppFontSize.s13,
                color: ColorManager.text,
              ),
            ),
          ],
        ),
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
  });

  final LibraryVideo video;
  final int index;
  final bool resuming;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = video;
    final duration = v.duration;
    final done = v.status == VideoStatus.watched;
    final progress = v.status == VideoStatus.inProgress && duration != null
        ? v.position.inMilliseconds / duration.inMilliseconds
        : null;
    final shape = BorderRadius.circular(AppRadii.notice);
    return Semantics(
      button: true,
      label: videoTitle(l10n, v),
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
                    FrameStill(index: index, thumbnail: v.thumbnail),
                    if (resuming)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: shape,
                          border: AppBorders.ring,
                        ),
                      ),
                    if (duration != null)
                      PositionedDirectional(
                        top: AppScale.s6,
                        end: AppScale.s6,
                        child: FrameBadge(child: Text(clock(duration))),
                      ),
                    if (done || progress != null)
                      FrameProgress(fraction: progress ?? 1, done: done),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppScale.s6),
            Text(
              videoTitle(l10n, v),
              maxLines: VideoCard.titleMaxLines,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.regular(
                size: AppFontSize.s13,
                color: ColorManager.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
