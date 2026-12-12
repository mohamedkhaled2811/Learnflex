import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/widgets/known_words_dialog.dart';
import 'package:learnflex/features/review/presentation/widgets/film_picker_dialog.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_state.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_labels.dart';
import 'package:learnflex/features/vocabulary/presentation/widgets/clip_dialog.dart';
import 'package:learnflex/features/vocabulary/presentation/widgets/export_dialog.dart';
import 'package:learnflex/features/vocabulary/presentation/widgets/notes_dialog.dart';
import 'package:learnflex/features/vocabulary/presentation/widgets/vocab_row.dart';

/// Every word the active learner saved: search, filters, play clip, notes,
/// export, review. Reads [VocabularyCubit] and [ProfilesCubit] from the tree.
///
/// Standalone it is a page of its own; embedded in the library's tabs it
/// drops its scaffold, ground and way back, which the shell above it gives.
class VocabularyScreen extends StatefulWidget {
  const VocabularyScreen({super.key, this.embedded = false, this.onOpenReview});

  /// Drawn inside the library's page rather than as a page of its own.
  final bool embedded;

  /// Opens the review tab for a film, or for everything due when null.
  /// Embedded only; standalone pushes the review route instead.
  final ValueChanged<String?>? onOpenReview;

  @override
  State<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends State<VocabularyScreen> {
  /// How long a search waits after the last keystroke, and how much scroll is
  /// left when the next page is fetched.
  static const _searchDelay = Duration(milliseconds: 250);
  static const _loadMoreAt = 400.0;

  final search = TextEditingController();
  final scroll = ScrollController();
  Timer? searchDelay;

  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      if (scroll.position.extentAfter < _loadMoreAt) {
        context.read<VocabularyCubit>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    searchDelay?.cancel();
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  VocabularyCubit get cubit => context.read<VocabularyCubit>();

  /// Runs a search once the typing stops.
  void onSearch(String text) {
    searchDelay?.cancel();
    searchDelay = Timer(
      _searchDelay,
      () => filter((f) => f.copyWith(query: text.trim())),
    );
  }

  void filter(VocabularyFilter Function(VocabularyFilter) change) =>
      cubit.filterBy(change);

  void snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> toggleKnown(VocabEntry e) async {
    final message = await cubit.setStatus(
      e,
      e.status == 'known' ? 'learning' : 'known',
    );
    if (message != null && mounted) {
      snack(context.l10n.couldntChangeTerm(e.term, message));
    }
  }

  /// Takes the entry out of the list at once and offers Undo for 5 s; without it
  /// the entry is deleted.
  void delete(VocabEntry e) {
    final vocabulary = cubit;
    final at = vocabulary.hide(e);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger
        .showSnackBar(
          SnackBar(
            content: Text(context.l10n.deletedTerm(e.term)),
            duration: const Duration(seconds: 5),
            persist: false,
            action: SnackBarAction(
              label: context.l10n.undo,
              onPressed: () => vocabulary.unhide(e, at),
            ),
          ),
        )
        .closed
        .then((reason) async {
          if (reason == SnackBarClosedReason.action) return;
          final message = await vocabulary.deleteForGood(e);
          if (message == null) return;
          vocabulary.unhide(e, at);
          if (mounted) {
            snack(context.l10n.couldntDeleteTerm(e.term, message));
          }
        });
  }

  Future<void> editNotes(VocabEntry e) async {
    final vocabulary = cubit;
    final notes = await showNotesDialog(context, e);
    if (notes == null) return;
    final message = await vocabulary.saveNotes(e, notes);
    if (message != null && mounted) {
      snack(context.l10n.couldntSaveNote(message));
    }
  }

  Future<void> onExportMenu(String choice) async {
    final vocabulary = cubit;
    final String? result;
    if (choice == 'import') {
      result = await showKnownWordsDialog(context);
    } else {
      result = await showDialog<String>(
        context: context,
        builder: (_) => BlocProvider.value(
          value: vocabulary,
          child: ExportDialog(
            format: choice,
            initialFilm: vocabulary.state.filter.mediaId,
          ),
        ),
      );
    }
    if (result == null || !mounted) return;
    snack(result);
    if (choice == 'import') vocabulary.refresh();
  }

  /// Reviews everything due, or the one film [film]. Answers whether the
  /// learner asked to review another film when it ended.
  Future<bool> review({String? film}) async {
    final openReview = widget.onOpenReview;
    if (widget.embedded && openReview != null) {
      openReview(film);
      return false;
    }
    final vocabulary = cubit;
    final learner = context.read<ProfilesCubit>().state.activeOrNull;
    final again = await Navigator.of(context).pushNamed(
      Routes.review,
      arguments: (
        film: film,
        nativeRtl: learner != null && Languages.isRtl(learner.nativeLang),
      ),
    );
    vocabulary.refresh();
    await vocabulary.loadSummary();
    return again == true;
  }

  /// Asks which film to review and reviews it, again for as long as the
  /// learner asks for another film.
  Future<void> reviewFilm() async {
    while (true) {
      if (!mounted) return;
      final film = await showDialog<String>(
        context: context,
        builder: (_) => FilmPickerDialog(films: cubit.state.films),
      );
      if (film == null || !mounted || !await review(film: film)) return;
    }
  }

  /// How wide a filter pill may grow before its choice is cut short, so a long
  /// film title does not push the other filters onto a second line.
  static const _pillMaxWidth = AppScale.s260;

  /// A filter pill that opens its choices ("Type: any ⌄").
  ///
  /// The menu carries each choice's place, not the choice itself: a menu that
  /// closes on a null value reads as dismissed, so "Any" could never be picked.
  Widget _menu<T>(
    String label,
    T value,
    Map<T, String> options,
    ValueChanged<T> onSelected,
  ) {
    final keys = options.keys.toList();
    return PopupMenuButton<int>(
      tooltip: label,
      initialValue: keys.indexOf(value),
      onSelected: (i) => onSelected(keys[i]),
      borderRadius: BorderRadius.circular(AppRadii.pill),
      itemBuilder: (_) => [
        for (final (i, text) in options.values.indexed)
          PopupMenuItem(value: i, child: Text(text)),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _pillMaxWidth),
        child: FilterPill(
          context.l10n.filterLabel(label, options[value] ?? ''),
          menu: true,
        ),
      ),
    );
  }

  Widget _header(VocabularyState state) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppScale.s14,
      AppScale.s14,
      AppScale.s20,
      AppScale.s14,
    ),
    child: Row(
      children: [
        if (!widget.embedded) ...[
          CtlButton(
            label: context.l10n.backToPlayer,
            onPressed: () => Navigator.pop(context),
            child: const Icon(AppIcons.back),
          ),
          const SizedBox(width: AppScale.s6),
        ],
        Flexible(
          child: Semantics(
            header: true,
            child: Text.rich(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              TextSpan(
                text: context.l10n.vocabulary,
                style: AppTextStyles.semiBold(size: AppFontSize.s20),
                children: [
                  TextSpan(
                    text: context.l10n.wordsTotal(state.total),
                    style: AppTextStyles.regular(
                      size: AppFontSize.s14_5,
                      color: ColorManager.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppScale.s24),
        Expanded(
          child: Container(
            height: AppScale.s40,
            padding: const EdgeInsets.symmetric(horizontal: AppScale.s16),
            decoration: BoxDecoration(
              color: ColorManager.fill,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Row(
              children: [
                const Icon(
                  AppIcons.search,
                  size: AppScale.s18,
                  color: ColorManager.muted,
                ),
                const SizedBox(width: AppScale.s10),
                Expanded(
                  child: TextField(
                    controller: search,
                    onChanged: onSearch,
                    style: AppTextStyles.sized(AppFontSize.s14_5),
                    decoration: InputDecoration.collapsed(
                      hintText: context.l10n.searchWordsHint,
                      hintStyle: AppTextStyles.mutedAt(AppFontSize.s14_5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppScale.s12),
        PillButton(
          label: context.l10n.reviewDue(state.dueCount),
          onPressed: state.dueCount == 0 ? null : review,
        ),
        const SizedBox(width: AppScale.s12),
        PillButton(
          label: context.l10n.reviewAFilm,
          ghost: true,
          onPressed: state.films.isEmpty ? null : reviewFilm,
        ),
        const SizedBox(width: AppScale.s12),
        PopupMenuButton<String>(
          tooltip: context.l10n.exportAndImport,
          onSelected: onExportMenu,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'csv',
              enabled: state.total > 0,
              child: Text(context.l10n.exportAsCsvMenu),
            ),
            PopupMenuItem(
              value: 'obsidian',
              enabled: state.total > 0,
              child: Text(context.l10n.exportAsObsidianMenu),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'import',
              child: Text(context.l10n.importKnownWordsMenu),
            ),
          ],
          child: Container(
            height: AppScale.s40,
            padding: const EdgeInsets.only(
              left: AppScale.s18,
              right: AppScale.s12,
            ),
            decoration: BoxDecoration(
              color: ColorManager.fillStrong,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.l10n.export,
                  style: AppTextStyles.semiBold(size: AppFontSize.s14_5),
                ),
                SizedBox(width: AppScale.s2),
                Icon(AppIcons.expand, size: AppScale.s20),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _filters(VocabularyState state) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppScale.s20,
      vertical: AppScale.s14,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Wrap(
            spacing: AppScale.s8,
            runSpacing: AppScale.s8,
            children: [
              for (final MapEntry(:key, :value) in statusFilters(
                context.l10n,
              ).entries)
                FilterPill(
                  value,
                  on: state.filter.status == key,
                  onTap: () => filter((f) => f.copyWith(status: key)),
                ),
              _menu<String?>(context.l10n.typeColumn, state.filter.kind, {
                null: context.l10n.filterAny,
                for (final k in vocabKinds) k: kindLabel(k),
              }, (k) => filter((f) => f.copyWith(kind: k))),
              _menu<String?>(context.l10n.filmColumn, state.filter.mediaId, {
                null: context.l10n.filterAny,
                for (final f in state.films) f.mediaId: f.title,
              }, (m) => filter((f) => f.copyWith(mediaId: m))),
              _menu<int?>(
                context.l10n.addedColumn,
                state.filter.sinceDays,
                addedFilters(context.l10n),
                (d) => filter((f) => f.copyWith(sinceDays: d)),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppScale.s8),
        _menu<String>(
          context.l10n.sortLabel,
          state.filter.sort,
          sortFilters(context.l10n),
          (s) => filter((f) => f.copyWith(sort: s)),
        ),
      ],
    ),
  );

  Widget _list(VocabularyState state) {
    final learner = context.watch<ProfilesCubit>().state.activeOrNull;
    final nativeRtl = learner != null && Languages.isRtl(learner.nativeLang);
    if (state.error case final String error) {
      return _message(
        context.l10n.couldntLoadVocabulary(error),
        color: ColorManager.error,
      );
    }
    if (state.entries.isEmpty) {
      return state.loading
          ? const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(minHeight: AppScale.s2),
            )
          : _message(context.l10n.noSavedWords);
    }
    return ListView.builder(
      controller: scroll,
      itemCount: state.entries.length,
      itemBuilder: (_, i) {
        final e = state.entries[i];
        return VocabRow(
          entry: e,
          last: i == state.entries.length - 1,
          nativeRtl: nativeRtl,
          onPlay: () => showClipDialog(context, e),
          onToggleKnown: () => toggleKnown(e),
          onNotes: () => editNotes(e),
          onDelete: () => delete(e),
        );
      },
    );
  }

  Widget _message(String text, {Color color = ColorManager.muted}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppScale.s24),
      child: Text(text, style: TextStyle(color: color)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final panel = GlassPanel(
      radius: AppRadii.bubble,
      child: BlocBuilder<VocabularyCubit, VocabularyState>(
        builder: (context, state) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(state),
            const Divider(height: AppScale.s1, color: ColorManager.glassBorder),
            _filters(state),
            const Divider(height: AppScale.s1, color: ColorManager.glassBorder),
            Expanded(child: _list(state)),
          ],
        ),
      ),
    );
    final framed = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppScale.s1080),
        child: Padding(
          padding: const EdgeInsets.all(AppSize.inset),
          child: panel,
        ),
      ),
    );
    // Embedded, the shell's ground and header stand in for this page's own.
    if (widget.embedded) return framed;
    return Scaffold(
      body: Backdrop(child: SafeArea(child: framed)),
    );
  }
}
