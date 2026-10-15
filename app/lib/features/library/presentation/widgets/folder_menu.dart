import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/library/domain/entities/library_folder.dart';

/// The folder's name on a glass pill; it opens the folders beside it (a show's
/// seasons) and the ones inside it.
class FolderMenu extends StatelessWidget {
  const FolderMenu({super.key, required this.folder, required this.onFolder});

  final LibraryFolder folder;
  final ValueChanged<String> onFolder;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final siblings = folder.siblings.isEmpty
        ? [
            FolderLink(
              path: folder.path,
              name: folder.name,
              count: folder.videos.length,
            ),
          ]
        : folder.siblings;
    return MenuAnchor(
      alignmentOffset: const Offset(0, AppScale.s8),
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(ColorManager.popupSurface),
        shadowColor: WidgetStatePropertyAll(ColorManager.liftShadow),
        elevation: WidgetStatePropertyAll(AppScale.s16),
        padding: WidgetStatePropertyAll(EdgeInsets.all(AppScale.s6)),
        minimumSize: WidgetStatePropertyAll(Size(LibrarySize.menuWidth, 0)),
        maximumSize: WidgetStatePropertyAll(
          Size(LibrarySize.menuWidth, double.infinity),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(AppRadii.menu)),
            side: BorderSide(color: ColorManager.glassBorder),
          ),
        ),
      ),
      menuChildren: [
        for (final f in siblings) _option(f, picked: f.path == folder.path),
        if (folder.children.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppScale.s12,
              AppScale.s10,
              AppScale.s12,
              AppScale.s4,
            ),
            child: Text(
              l10n.insideFolder(folder.name),
              style: AppTextStyles.mutedAt(AppFontSize.s13),
            ),
          ),
          for (final f in folder.children) _option(f, picked: false),
        ],
      ],
      builder: (context, menu, _) => GlassPanel(
        radius: AppRadii.pill,
        child: TextButton(
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, AppSize.controlButton),
            padding: const EdgeInsetsDirectional.only(
              start: AppScale.s18,
              end: AppScale.s14,
            ),
            shape: const StadiumBorder(),
            foregroundColor: ColorManager.white,
            textStyle: AppTextStyles.semiBold(size: AppFontSize.s15),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(folder.name),
              const SizedBox(width: AppScale.s8),
              const Icon(AppIcons.expand, size: AppScale.s18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(FolderLink f, {required bool picked}) => Builder(
    builder: (context) => Padding(
      padding: const EdgeInsets.only(bottom: AppScale.s2),
      child: MenuItemButton(
        onPressed: picked ? null : () => onFolder(f.path),
        style: MenuItemButton.styleFrom(
          minimumSize: const Size(
            LibrarySize.menuWidth - AppScale.s12,
            AppSize.controlButton,
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppScale.s12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.notice),
          ),
          backgroundColor: picked ? ColorManager.accentFill : null,
          foregroundColor: picked ? ColorManager.white : ColorManager.option,
          disabledForegroundColor: ColorManager.white,
          textStyle: AppTextStyles.semiBold(size: AppFontSize.s15),
        ),
        trailingIcon: Text(
          context.l10n.videoCount(f.count),
          style: AppTextStyles.medium(
            size: AppFontSize.s13,
            color: ColorManager.muted,
          ),
        ),
        child: Text(f.name, overflow: TextOverflow.ellipsis),
      ),
    ),
  );
}
