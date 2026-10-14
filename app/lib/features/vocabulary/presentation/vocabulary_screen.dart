import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/core/strings/translations.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/widgets/known_words_dialog.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_state.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_labels.dart';
import 'package:learnflex/features/vocabulary/presentation/widgets/clip_dialog.dart';
import 'package:learnflex/features/vocabulary/presentation/widgets/export_dialog.dart';
import 'package:learnflex/features/vocabulary/presentation/widgets/notes_dialog.dart';
import 'package:learnflex/features/vocabulary/presentation/widgets/vocab_row.dart';
import 'package:learnflex/routes_manager.dart';

/// Every word the active learner saved: search, filters, play clip, notes,
/// export, review. Reads [VocabularyCubit] and [ProfilesCubit] from the tree.
class VocabularyScreen extends StatefulWidget {
  const VocabularyScreen({super.key});

  @override
  State<VocabularyScreen> createState() => _VocabularyScreenState();
}

class _VocabularyScreenState extends State<VocabularyScreen> {
  final search = TextEditingController();
  final scroll = ScrollController();
  Timer? searchDelay;

  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      if (scroll.position.extentAfter < 400) {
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

  /// Runs a search a quarter of a second after the last keystroke.
  void onSearch(String text) {
    searchDelay?.cancel();
    searchDelay = Timer(
      const Duration(milliseconds: 250),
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
      snack(
        tr(
          AppStrings.couldntChangeTerm,
          values: {'term': e.term, 'message': message},
        ),
      );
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
            content: Text(tr(AppStrings.deletedTerm, values: {'term': e.term})),
            duration: const Duration(seconds: 5),
            persist: false,
            action: SnackBarAction(
              label: tr(AppStrings.undo),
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
            snack(
              tr(
                AppStrings.couldntDeleteTerm,
                values: {'term': e.term, 'message': message},
              ),
            );
          }
        });
  }

  Future<void> editNotes(VocabEntry e) async {
    final vocabulary = cubit;
    final notes = await showNotesDialog(context, e);
    if (notes == null) return;
    final message = await vocabulary.saveNotes(e, notes);
    if (message != null && mounted) {
      snack(tr(AppStrings.couldntSaveNote, values: {'message': message}));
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

  Future<void> review() async {
    final vocabulary = cubit;
    final learner = context.read<ProfilesCubit>().state.activeOrNull;
    await Navigator.of(context).pushNamed(
      Routes.review,
      arguments: learner != null && Languages.isRtl(learner.nativeLang),
    );
    vocabulary.refresh();
    vocabulary.loadSummary();
  }

  /// A filter pill that opens its choices ("Type: any ⌄").
  Widget _menu<T>(
    String label,
    T value,
    Map<T, String> options,
    ValueChanged<T> onSelected,
  ) => PopupMenuButton<T>(
    tooltip: label,
    initialValue: value,
    onSelected: onSelected,
    borderRadius: BorderRadius.circular(AppRadii.pill),
    itemBuilder: (_) => [
      for (final MapEntry(:key, :value) in options.entries)
        PopupMenuItem(value: key, child: Text(value)),
    ],
    child: FilterPill(
      tr(
        AppStrings.filterLabel,
        values: {'label': label, 'value': options[value]},
      ),
      menu: true,
    ),
  );

  Widget _header(VocabularyState state) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppScale.s14,
      AppScale.s14,
      AppScale.s20,
      AppScale.s14,
    ),
    child: Row(
      children: [
        CtlButton(
          label: tr(AppStrings.backToPlayer),
          onPressed: () => Navigator.pop(context),
          child: const Icon(Icons.chevron_left_rounded),
        ),
        const SizedBox(width: AppScale.s6),
        Text.rich(
          TextSpan(
            text: tr(AppStrings.vocabulary),
            style: AppTextStyles.semiBold(size: AppFontSize.s20),
            children: [
              TextSpan(
                text: trCount(
                  state.total,
                  AppStrings.wordsTotalOne,
                  AppStrings.wordsTotalOther,
                ),
                style: AppTextStyles.regular(
                  size: AppFontSize.s14_5,
                  color: ColorManager.muted,
                ),
              ),
            ],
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
                  Icons.search_rounded,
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
                      hintText: tr(AppStrings.searchWordsHint),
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
          label: tr(AppStrings.reviewDue, values: {'n': state.dueCount}),
          onPressed: state.dueCount == 0 ? null : review,
        ),
        const SizedBox(width: AppScale.s12),
        PopupMenuButton<String>(
          tooltip: tr(AppStrings.exportAndImport),
          onSelected: onExportMenu,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'csv',
              enabled: state.total > 0,
              child: Text(tr(AppStrings.exportAsCsvMenu)),
            ),
            PopupMenuItem(
              value: 'obsidian',
              enabled: state.total > 0,
              child: Text(tr(AppStrings.exportAsObsidianMenu)),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'import',
              child: Text(tr(AppStrings.importKnownWordsMenu)),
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
                  tr(AppStrings.export),
                  style: AppTextStyles.semiBold(size: AppFontSize.s14_5),
                ),
                SizedBox(width: AppScale.s2),
                Icon(Icons.keyboard_arrow_down_rounded, size: AppScale.s20),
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
              for (final MapEntry(:key, :value) in statusFilters().entries)
                FilterPill(
                  value,
                  on: state.filter.status == key,
                  onTap: () => filter((f) => f.copyWith(status: key)),
                ),
              _menu<String?>(tr(AppStrings.typeColumn), state.filter.kind, {
                null: anyChoice,
                for (final k in vocabKinds) k: kindLabel(k),
              }, (k) => filter((f) => f.copyWith(kind: k))),
              _menu<String?>(tr(AppStrings.filmColumn), state.filter.mediaId, {
                null: anyChoice,
                for (final f in state.films) f.mediaId: f.title,
              }, (m) => filter((f) => f.copyWith(mediaId: m))),
              _menu<int?>(
                tr(AppStrings.addedColumn),
                state.filter.sinceDays,
                addedFilters(),
                (d) => filter((f) => f.copyWith(sinceDays: d)),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppScale.s8),
        _menu<String>(
          tr(AppStrings.sortLabel),
          state.filter.sort,
          sortFilters(),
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
        tr(AppStrings.couldntLoadVocabulary, values: {'error': error}),
        color: ColorManager.error,
      );
    }
    if (state.entries.isEmpty) {
      return state.loading
          ? const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(minHeight: AppScale.s2),
            )
          : _message(tr(AppStrings.noSavedWords));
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
  Widget build(BuildContext context) => Scaffold(
    body: Backdrop(
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppScale.s1080),
            child: Padding(
              padding: const EdgeInsets.all(AppSize.inset),
              child: GlassPanel(
                radius: AppRadii.bubble,
                child: BlocBuilder<VocabularyCubit, VocabularyState>(
                  builder: (context, state) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(state),
                      const Divider(
                        height: AppScale.s1,
                        color: ColorManager.glassBorder,
                      ),
                      _filters(state),
                      const Divider(
                        height: AppScale.s1,
                        color: ColorManager.glassBorder,
                      ),
                      Expanded(child: _list(state)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
