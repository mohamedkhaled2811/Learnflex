import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/library/presentation/library_labels.dart';
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';

/// A folder in the grid: its first video's frame on a stack of sheets, with
/// how many videos it holds and how many were watched, then its name, what the
/// learner knows of it and the video to play next.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.folder,
    required this.index,
    required this.onOpen,
    this.resuming = false,
  });

  /// How many sheets stack behind the frame.
  static const _sheets = 2;

  final VideoFolder folder;

  /// Its first video's place in the library, which picks its placeholder frame.
  final int index;
  final VoidCallback onOpen;

  /// Whether it holds the video the hero offers to resume.
  final bool resuming;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = folder;
    final total = f.videos.length;
    final next = f.next;
    final known = f.knownPercent;
    return LibraryTile(
      label: l10n.folderCard(f.name, total),
      onOpen: onOpen,
      frame: (lifted) => Stack(
        fit: StackFit.expand,
        children: [
          // Farthest first.
          for (final (depth, color) in const [
            (_sheets, ColorManager.folderSheetBack),
            (1, ColorManager.folderSheet),
          ])
            PositionedDirectional(
              top: LibrarySize.folderSheetRise * (_sheets - depth),
              start: LibrarySize.folderSheetInset * depth,
              end: LibrarySize.folderSheetInset * depth,
              height: AppScale.s24,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(AppRadii.thumb),
                ),
              ),
            ),
          Positioned.fill(
            top: LibrarySize.folderSheetRise * _sheets,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.thumb),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FrameStill(index: index, thumbnail: f.videos.first.thumbnail),
                  if (resuming) const ContinueMark(),
                  FrameHover(lifted: lifted, icon: AppIcons.folderOpen),
                  FrameBadge(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(AppIcons.folder),
                        const SizedBox(width: AppScale.s4),
                        Text(l10n.videoCount(total)),
                      ],
                    ),
                  ),
                  if (f.watched > 0)
                    FrameProgress(
                      fraction: f.watched / total,
                      done: f.watched == total,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            f.name,
            maxLines: VideoCard.titleMaxLines,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.semiBold(
              size: AppFontSize.s17,
              color: ColorManager.white,
            ),
          ),
          const SizedBox(height: AppScale.s4),
          Wrap(
            spacing: AppScale.s10,
            runSpacing: AppScale.s4,
            children: [
              if (known != null) KnownLine(percent: known),
              Text(
                l10n.watchedOfTotal(f.watched, total),
                style: AppTextStyles.mutedAt(AppFontSize.s14),
              ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: AppScale.s4),
            FileLine(l10n.upNextVideo(videoTitle(l10n, next))),
          ],
        ],
      ),
    );
  }
}
