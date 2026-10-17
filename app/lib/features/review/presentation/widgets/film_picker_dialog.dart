import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/vocabulary/domain/entities/film.dart';

/// Asks which film to review. Pops with the film's media id; a film with
/// nothing left to learn cannot be picked. The search button opens a field
/// that narrows the films by title.
class FilmPickerDialog extends StatefulWidget {
  const FilmPickerDialog({super.key, required this.films});

  final List<Film> films;

  @override
  State<FilmPickerDialog> createState() => _FilmPickerDialogState();
}

class _FilmPickerDialogState extends State<FilmPickerDialog> {
  final query = TextEditingController();
  var searching = false;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void closeSearch() => setState(() {
    searching = false;
    query.clear();
  });

  @override
  Widget build(BuildContext context) {
    final q = query.text.trim().toLowerCase();
    final films = [
      for (final f in widget.films)
        if (q.isEmpty || f.title.toLowerCase().contains(q)) f,
    ];
    return AlertDialog(
      // No blur behind a dialog, so the glass fill would show the screen under it.
      backgroundColor: ColorManager.menuSurface,
      title: SizedBox(
        height: AppSize.controlButton,
        child: Row(
          children: [
            Expanded(
              child: searching
                  ? TextField(
                      controller: query,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      style: AppTextStyles.sized(AppFontSize.s15),
                      decoration: InputDecoration(
                        hintText: context.l10n.searchFilms,
                        prefixIcon: const Icon(
                          AppIcons.search,
                          size: AppScale.s18,
                        ),
                        suffixIcon: IconButton(
                          tooltip: context.l10n.closeSearch,
                          onPressed: closeSearch,
                          icon: const Icon(AppIcons.close, size: AppScale.s18),
                        ),
                      ),
                    )
                  : Text(context.l10n.pickFilmTitle),
            ),
            if (!searching)
              IconButton(
                tooltip: context.l10n.searchFilms,
                onPressed: () => setState(() => searching = true),
                icon: const Icon(AppIcons.search),
              ),
            IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.pop(context),
              icon: const Icon(AppIcons.close),
            ),
          ],
        ),
      ),
      content: SizedBox(
        width: AppSize.dialogMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.l10n.pickFilmBlurb, style: AppTextStyles.muted),
            const SizedBox(height: AppScale.s14),
            Flexible(
              child: films.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppScale.s24),
                      child: Text(
                        context.l10n.noFilmMatches(query.text.trim()),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.muted,
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: films.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppScale.s8),
                      itemBuilder: (_, i) => _FilmRow(
                        film: films[i],
                        onPick: () => Navigator.pop(context, films[i].mediaId),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One film: its title, how many words are saved and still being learned, and
/// how many are due.
class _FilmRow extends StatelessWidget {
  const _FilmRow({required this.film, required this.onPick});

  final Film film;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final learnable = film.learning > 0;
    final (badge, badgeColor) = !learnable
        ? (context.l10n.filmNothingToLearn, ColorManager.known)
        : film.due > 0
        ? (context.l10n.filmDueCount(film.due), ColorManager.expression)
        : (context.l10n.filmNoneDue, ColorManager.muted);
    final shape = BorderRadius.circular(AppRadii.subtitle);
    return Opacity(
      opacity: learnable ? 1 : AppOpacity.disabled,
      child: Material(
        color: ColorManager.fillFaint,
        borderRadius: shape,
        child: InkWell(
          onTap: learnable ? onPick : null,
          borderRadius: shape,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppScale.s14,
              vertical: AppScale.s12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        film.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.semiBold(size: AppFontSize.s15),
                      ),
                      const SizedBox(height: AppScale.s2),
                      Text(
                        learnable
                            ? context.l10n.filmLearningCount(
                                film.count,
                                film.learning,
                              )
                            : context.l10n.filmAllKnown(film.count),
                        style: AppTextStyles.mutedAt(AppFontSize.s13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppScale.s12),
                Text(
                  badge,
                  style: AppTextStyles.semiBold(
                    size: AppFontSize.s13,
                    color: badgeColor,
                  ),
                ),
                const SizedBox(width: AppScale.s4),
                const Icon(
                  AppIcons.forward,
                  size: AppScale.s18,
                  color: ColorManager.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
