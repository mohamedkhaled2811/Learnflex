import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/logo_mark.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/widgets/glass_segments.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/widgets/profile_avatar.dart';
import 'package:learnflex/features/settings/presentation/provider_settings_dialog.dart';

/// The library's top bar: the app's name, where to go, and the library's
/// search, a reread of its folders, the settings and the learner.
class LibraryHeader extends StatefulWidget {
  const LibraryHeader({
    super.key,
    required this.gutter,
    required this.onVocabulary,
    required this.onReview,
    required this.onRefresh,
    required this.onProfile,
    this.searchable = true,
  });

  final double gutter;
  final VoidCallback onVocabulary;
  final VoidCallback onReview;

  /// Reads the library's folders again, for the files added since.
  final VoidCallback onRefresh;

  final VoidCallback onProfile;

  /// Whether there is a library to search.
  final bool searchable;

  @override
  State<LibraryHeader> createState() => _LibraryHeaderState();
}

class _LibraryHeaderState extends State<LibraryHeader> {
  final search = TextEditingController();
  bool searching = false;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void closeSearch() {
    search.clear();
    context.read<LibraryCubit>().search('');
    setState(() => searching = false);
  }

  /// The settings hold the media folders too, so the library is read again once
  /// they have been closed.
  Future<void> openSettings() async {
    final library = context.read<LibraryCubit>();
    await showProviderSettingsDialog(context);
    library.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final provider = context.select((LibraryCubit c) => c.state.provider);
    final learner = context.watch<ProfilesCubit>().state.activeOrNull;
    final brand = Wordmark(
      markSize: LibrarySize.logo,
      style: AppTextStyles.bold(
        size: AppFontSize.s22,
        color: ColorManager.white,
      ),
    );
    final nav = GlassSegments(
      labels: [l10n.library, l10n.vocabulary, l10n.review],
      selected: 0,
      onChanged: (i) => switch (i) {
        1 => widget.onVocabulary(),
        2 => widget.onReview(),
        _ => null,
      },
    );
    final tools = Wrap(
      spacing: AppScale.s8,
      runSpacing: AppScale.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (widget.searchable)
          searching
              ? _SearchBox(controller: search, onClose: closeSearch)
              : GlassPanel(
                  radius: AppRadii.pill,
                  child: CtlButton(
                    label: l10n.searchLibrary,
                    onPressed: () => setState(() => searching = true),
                    child: const Icon(
                      AppIcons.search,
                      size: AppSize.controlIconSmall,
                    ),
                  ),
                ),
        if (widget.searchable)
          GlassPanel(
            radius: AppRadii.pill,
            child: CtlButton(
              label: l10n.refreshLibrary,
              onPressed: widget.onRefresh,
              child: const Icon(
                AppIcons.refresh,
                size: AppSize.controlIconSmall,
              ),
            ),
          ),
        if (provider != null) ...[
          GlassPanel(
            radius: AppRadii.pill,
            child: SizedBox(
              height: AppSize.controlButton,
              child: CtlButton(
                label: l10n.settings,
                onPressed: openSettings,
                child: const Icon(
                  AppIcons.tune,
                  size: AppSize.controlIconSmall,
                ),
              ),
            ),
          ),
        ],
        if (learner != null) ...[
          Tooltip(
            message: l10n.profileLabel(learner.name),
            child: Semantics(
              button: true,
              label: l10n.profileLabel(learner.name),
              child: InkWell(
                onTap: widget.onProfile,
                customBorder: AppBorders.circle,
                child: ExcludeSemantics(
                  child: ProfileAvatar(
                    profile: learner,
                    radius: AppSize.controlButton / 2,
                    fontSize: AppFontSize.s17,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget.gutter,
        vertical: AppScale.s22,
      ),
      child: LayoutBuilder(
        builder: (context, box) => box.maxWidth >= LibrarySize.headerRow
            ? Row(
                children: [
                  brand,
                  const SizedBox(width: AppScale.s28),
                  nav,
                  const Spacer(),
                  tools,
                ],
              )
            : Wrap(
                spacing: AppScale.s28,
                runSpacing: AppScale.s16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [brand, nav, tools],
              ),
      ),
    );
  }
}

/// The search box the search button opens into.
class _SearchBox extends StatelessWidget {
  const _SearchBox({required this.controller, required this.onClose});

  final TextEditingController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => GlassPanel(
    radius: AppRadii.pill,
    child: SizedBox(
      width: LibrarySize.searchWidth,
      height: AppSize.controlButton,
      child: Row(
        children: [
          const SizedBox(width: AppScale.s16),
          const Icon(
            AppIcons.search,
            size: AppSize.controlIconSmall,
            color: ColorManager.muted,
          ),
          const SizedBox(width: AppScale.s8),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              onChanged: context.read<LibraryCubit>().search,
              style: AppTextStyles.sized(
                AppFontSize.s15,
                color: ColorManager.white,
              ),
              decoration: InputDecoration.collapsed(
                hintText: context.l10n.searchVideosHint,
                hintStyle: AppTextStyles.mutedAt(AppFontSize.s15),
              ),
            ),
          ),
          CtlButton(
            label: context.l10n.close,
            onPressed: onClose,
            child: const Icon(AppIcons.close, size: AppScale.s18),
          ),
        ],
      ),
    ),
  );
}
