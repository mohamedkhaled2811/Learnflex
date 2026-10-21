import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';
import 'package:learnflex/features/library/presentation/widgets/glass_segments.dart';
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';

/// The library's videos: its title, the way to add another folder and the
/// filter, then the grid of cards.
class VideosSection extends StatelessWidget {
  const VideosSection({
    super.key,
    required this.state,
    required this.gutter,
    required this.onAddFolder,
    required this.onOpen,
  });

  final LibraryState state;
  final double gutter;

  /// Adds a folder of videos to the library.
  final VoidCallback onAddFolder;

  final ValueChanged<LibraryVideo> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final library = state.library!;
    final shown = state.shown;
    const filters = LibraryFilter.values;
    final empty = switch (state) {
      _ when library.videos.isEmpty => l10n.noVideosHere,
      _ when state.query.isNotEmpty => l10n.noVideosMatch(state.query),
      LibraryState(filter: LibraryFilter.inProgress) => l10n.nothingInProgress,
      _ => l10n.allWatched,
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: LibrarySize.contentMax),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            gutter,
            AppScale.s8,
            gutter,
            AppScale.s96,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: AppScale.s16,
                runSpacing: AppScale.s12,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Wrap(
                    spacing: AppScale.s12,
                    runSpacing: AppScale.s12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          library.isSeries ? l10n.episodes : l10n.videos,
                          style: AppTextStyles.semiBold(
                            size: AppFontSize.s28,
                            color: ColorManager.white,
                          ),
                        ),
                      ),
                      GlassPanel(
                        radius: AppRadii.pill,
                        child: CtlButton(
                          label: l10n.addFolder,
                          onPressed: onAddFolder,
                          child: const Icon(
                            AppIcons.add,
                            size: AppSize.controlIconSmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                  GlassSegments(
                    semanticLabel: l10n.filterVideos,
                    labels: [
                      l10n.filterAll,
                      l10n.filterUnwatched,
                      l10n.filterInProgress,
                    ],
                    counts: [for (final f in filters) state.count(f)],
                    selected: state.filter.index,
                    onChanged: (i) =>
                        context.read<LibraryCubit>().filterBy(filters[i]),
                  ),
                ],
              ),
              const SizedBox(height: AppScale.s8),
              Text(
                '${l10n.videoCount(library.videos.length)}'
                ' · ${l10n.folderCount(library.folders.length)}',
                style: AppTextStyles.mutedAt(AppFontSize.s14),
              ),
              const SizedBox(height: AppScale.s24),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppScale.s48),
                  child: Text(
                    empty,
                    style: AppTextStyles.mutedAt(AppFontSize.s16),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, box) {
                    const gap = AppScale.s24;
                    final columns =
                        ((box.maxWidth + gap) / (LibrarySize.tileMin + gap))
                            .floor()
                            .clamp(1, 99);
                    final width =
                        (box.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: AppScale.s32,
                      children: [
                        for (final v in shown)
                          SizedBox(
                            width: width,
                            child: VideoCard(
                              video: v,
                              index: library.videos.indexOf(v),
                              resuming: v.path == library.resume?.path,
                              onOpen: () => onOpen(v),
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
