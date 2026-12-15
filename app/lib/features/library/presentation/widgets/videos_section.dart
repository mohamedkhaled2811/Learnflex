import 'dart:math' as math;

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
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';
import 'package:learnflex/features/library/presentation/widgets/folder_card.dart';
import 'package:learnflex/features/library/presentation/widgets/glass_segments.dart';
import 'package:learnflex/features/library/presentation/widgets/hover_preview_frame.dart';
import 'package:learnflex/features/library/presentation/widgets/video_card.dart';

/// The centred content box both the heading lines and a grid row sit in:
/// at most [LibrarySize.contentMax] wide, with the page's side [gutter].
Widget _framed(double gutter, Widget child) => Center(
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: LibrarySize.contentMax),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: child,
    ),
  ),
);

/// The grid's heading lines: the browsed folder's title, or the way back up
/// to the library's root, the way to add another folder and the filter, and
/// how many videos and folders the count names. The library screen lays
/// this over the hero's foot in the hero's own box, so its glass panels
/// blur the hero behind them continuously.
class VideosHeading extends StatelessWidget {
  const VideosHeading({
    super.key,
    required this.state,
    required this.gutter,
    required this.onAddFolder,
    required this.onUp,
  });

  final LibraryState state;
  final double gutter;

  /// Adds a folder of videos to the library.
  final VoidCallback onAddFolder;

  /// Goes back up to the folder that many levels below the root.
  final ValueChanged<int> onUp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final library = state.library!;
    final folder = state.folder;
    final opened = state.opened;
    final shown = state.shown;
    const filters = LibraryFilter.values;
    final empty = switch (state) {
      _ when library.videos.isEmpty => l10n.noVideosHere,
      _ when state.query.isNotEmpty => l10n.noVideosMatch(state.query),
      LibraryState(filter: LibraryFilter.inProgress) => l10n.nothingInProgress,
      _ => l10n.allWatched,
    };
    final subfolders = folder.entries.whereType<VideoFolder>().length;
    final counts = opened.isEmpty
        ? '${l10n.videoCount(library.videos.length)}'
              ' · ${l10n.folderCount(library.folders.length)}'
        : [
            l10n.videoCount(folder.videos.length),
            if (subfolders > 0) l10n.folderCount(subfolders),
          ].join(' · ');
    return _framed(
      gutter,
      Padding(
        padding: const EdgeInsets.only(top: AppScale.s8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppScale.s16,
              runSpacing: AppScale.s12,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                if (opened.isEmpty)
                  Wrap(
                    spacing: AppScale.s12,
                    runSpacing: AppScale.s12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _Heading(
                        folder.isSeries && state.query.isEmpty
                            ? l10n.episodes
                            : l10n.videos,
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
                  )
                else
                  _Trail(opened: opened, onUp: onUp),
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
            Semantics(
              header: true,
              child: Text(
                counts,
                style: AppTextStyles.mutedAt(AppFontSize.s14),
              ),
            ),
            const SizedBox(height: AppScale.s24),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppScale.s48),
                child: Text(
                  empty,
                  style: AppTextStyles.mutedAt(AppFontSize.s16),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The grid of the folder being browsed: its videos and subfolders as rows.
///
/// A sliver for the library's scroll view, complementing the heading in the
/// hero's box: each row of the grid is one item, so off-screen rows are
/// never built. A folder card takes a row of its own at the content width;
/// videos run [LibrarySize.tileMin] or wider, packed like the rows of a
/// wrap, with the same gaps.
class VideosSection extends StatelessWidget {
  const VideosSection({
    super.key,
    required this.state,
    required this.gutter,
    required this.onOpen,
    required this.onBrowse,
    this.hoverController,
  });

  final LibraryState state;
  final double gutter;

  final ValueChanged<LibraryVideo> onOpen;

  /// Browses one of the folder's subfolders.
  final ValueChanged<VideoFolder> onBrowse;

  /// The shared hover engine above the cards; null keeps stills.
  final HoverPreviewController? hoverController;

  @override
  Widget build(BuildContext context) {
    final library = state.library!;
    final shown = state.shown;
    final contentWidth =
        (math.min(MediaQuery.sizeOf(context).width, LibrarySize.contentMax) -
                gutter * 2)
            .clamp(0.0, double.infinity);
    const gap = AppScale.s16;
    final columns = ((contentWidth + gap) / (LibrarySize.tileMin + gap))
        .floor()
        .clamp(1, 99);
    final tileWidth = (contentWidth - gap * (columns - 1)) / columns;
    final resume = library.resume?.path;
    // Each video's placeholder glow is picked by its place in the library:
    // one pass over the videos names every place, where asking the list for
    // each card's place costs a scan per card.
    final indexByPath = <String, int>{
      for (final (i, v) in library.videos.indexed) v.path: i,
    };
    // The grid as rows: a folder alone in its row, videos packed [columns]
    // to a row, until the next folder or the end.
    final rows = <List<LibraryEntry>>[];
    var run = <LibraryEntry>[];
    void flush() {
      if (run.isEmpty) return;
      rows.add(run);
      run = [];
    }

    for (final e in shown) {
      if (e is VideoFolder) {
        flush();
        rows.add([e]);
      } else {
        run.add(e);
        if (run.length == columns) flush();
      }
    }
    flush();

    Widget rowAt(int row) {
      final entries = rows[row];
      final last = row == rows.length - 1;
      final Widget line = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, e) in entries.indexed) ...[
            if (i > 0) const SizedBox(width: gap),
            SizedBox(
              width: e is VideoFolder ? contentWidth : tileWidth,
              child: switch (e) {
                VideoEntry(:final video) => VideoCard(
                  key: ValueKey(video.path),
                  video: video,
                  index: indexByPath[video.path] ?? 0,
                  resuming: video.path == resume,
                  onOpen: () => onOpen(video),
                  hoverController: hoverController,
                ),
                VideoFolder() => FolderCard(
                  key: ValueKey(e.path),
                  folder: e,
                  index: indexByPath[e.videos.first.path] ?? 0,
                  filter: state.filter,
                  resume: resume,
                  onOpen: () => onBrowse(e),
                  onPlay: onOpen,
                  hoverController: hoverController,
                ),
              },
            ),
          ],
        ],
      );
      return RepaintBoundary(
        child: _framed(
          gutter,
          Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : gap),
            child: line,
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.only(bottom: AppScale.s96),
      sliver: SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, index) => rowAt(index),
      ),
    );
  }
}

/// The section's title.
class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppTextStyles.semiBold(
        size: AppFontSize.s28,
        color: ColorManager.white,
      ),
    ),
  );
}

/// The way back up from an opened folder: a back button, then the library's
/// root and each folder opened on the way down, the last one as the title.
class _Trail extends StatelessWidget {
  const _Trail({required this.opened, required this.onUp});

  final List<VideoFolder> opened;
  final ValueChanged<int> onUp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const chevron = Icon(
      AppIcons.forward,
      size: AppSize.controlIconSmall,
      color: ColorManager.muted,
    );
    final crumb = AppTextStyles.semiBold(
      size: AppFontSize.s17,
      color: ColorManager.muted,
    );
    final crumbButton = TextButton.styleFrom(
      textStyle: crumb,
      foregroundColor: ColorManager.muted,
    );
    return Wrap(
      spacing: AppScale.s4,
      runSpacing: AppScale.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        GlassPanel(
          radius: AppRadii.pill,
          child: CtlButton(
            label: l10n.folderUp,
            onPressed: () => onUp(opened.length - 1),
            child: const Icon(AppIcons.back, size: AppSize.controlIconSmall),
          ),
        ),
        const SizedBox(width: AppScale.s8),
        TextButton(
          onPressed: () => onUp(0),
          style: crumbButton,
          child: Text(l10n.videos),
        ),
        for (final (depth, f) in opened.indexed) ...[
          chevron,
          for (final (i, name) in f.names.indexed) ...[
            if (i > 0) chevron,
            if (depth == opened.length - 1 && i == f.names.length - 1)
              _Heading(name)
            else if (i == f.names.length - 1)
              TextButton(
                onPressed: () => onUp(depth + 1),
                style: crumbButton,
                child: Text(name),
              )
            else
              Text(name, style: crumb),
          ],
        ],
      ],
    );
  }
}
