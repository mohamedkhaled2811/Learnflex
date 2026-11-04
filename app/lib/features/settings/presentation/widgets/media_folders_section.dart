import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';
import 'package:learnflex/features/settings/presentation/cubit/media_folders_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/media_folders_state.dart';

/// The folders the library reads videos from: the ones it reads, and the way to
/// add and drop one. A change applies at once, without the dialog's Save.
class MediaFoldersSection extends StatelessWidget {
  const MediaFoldersSection({super.key});

  /// Asks the operating system for a folder and adds it.
  Future<void> _add(BuildContext context) async {
    final path = await getDirectoryPath(
      confirmButtonText: context.l10n.chooseFolder,
    );
    if (path == null || !context.mounted) return;
    await context.read<MediaFoldersCubit>().add(path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocBuilder<MediaFoldersCubit, MediaFoldersState>(
      builder: (context, state) {
        final cubit = context.read<MediaFoldersCubit>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  l10n.mediaFolders,
                  style: AppTextStyles.semiBold(size: AppFontSize.s22),
                ),
                const Spacer(),
                if (state.loading)
                  const SizedBox.square(
                    dimension: AppScale.s16,
                    child: CircularProgressIndicator(strokeWidth: AppScale.s2),
                  ),
              ],
            ),
            const SizedBox(height: AppScale.s6),
            Text(
              l10n.mediaFoldersBody,
              style: AppTextStyles.mutedAt(AppFontSize.s13),
            ),
            const SizedBox(height: AppScale.s12),
            if (!state.loading && state.folders.isEmpty)
              Text(
                l10n.noMediaFolders,
                style: AppTextStyles.mutedAt(AppFontSize.s14),
              ),
            for (final folder in state.folders)
              _FolderRow(
                folder: folder,
                removable: !state.busy,
                onRemove: () => cubit.remove(folder.path),
              ),
            if (state.error case final String error)
              Padding(
                padding: const EdgeInsets.only(top: AppScale.s8),
                child: Text(
                  l10n.mediaFoldersError(error),
                  style: AppTextStyles.error,
                ),
              ),
            const SizedBox(height: AppScale.s8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: state.busy ? null : () => _add(context),
                icon: const Icon(AppIcons.add, size: AppScale.s18),
                label: Text(l10n.addFolder),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One folder the library reads: its name, its path and how many videos it
/// holds, with the button that stops reading it.
class _FolderRow extends StatelessWidget {
  const _FolderRow({
    required this.folder,
    required this.removable,
    required this.onRemove,
  });

  final MediaFolder folder;
  final bool removable;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: AppScale.s10),
    decoration: const BoxDecoration(border: AppBorders.aboveRow),
    child: Row(
      children: [
        const Icon(
          AppIcons.folder,
          size: AppScale.s18,
          color: ColorManager.muted,
        ),
        const SizedBox(width: AppScale.s10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                folder.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.semiBold(
                  size: AppFontSize.s15,
                  color: ColorManager.white,
                ),
              ),
              Text(
                folder.path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.mutedAt(AppFontSize.s12),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppScale.s10),
        Text(
          context.l10n.videoCount(folder.count),
          style: AppTextStyles.mutedAt(AppFontSize.s13),
        ),
        const SizedBox(width: AppScale.s6),
        if (removable)
          CtlButton(
            label: context.l10n.removeFolder,
            onPressed: onRemove,
            child: const Icon(AppIcons.delete, size: AppSize.controlIconSmall),
          ),
      ],
    ),
  );
}
