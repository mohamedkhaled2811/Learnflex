import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/strings/translations.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';

/// The status filter's choices; null is "any".
Map<String?, String> statusFilters() => {
  null: tr(AppStrings.statusAll),
  'learning': tr(AppStrings.statusLearning),
  'known': tr(AppStrings.statusKnown),
  'unknown': tr(AppStrings.statusUnknown),
};

/// The sort menu's choices, keyed by the sort names the API takes.
Map<String, String> sortFilters() => {
  VocabularySort.newest: tr(AppStrings.sortNewest),
  VocabularySort.oldest: tr(AppStrings.sortOldest),
  VocabularySort.az: tr(AppStrings.sortAz),
  VocabularySort.due: tr(AppStrings.sortDue),
};

/// The "Added" menu's choices: saved within this many days, or any time.
Map<int?, String> addedFilters() => {
  null: tr(AppStrings.addedAnyTime),
  7: tr(AppStrings.addedLastWeek),
  30: tr(AppStrings.addedLastMonth),
};

/// The value the filtering menus offer for "this filter is not used".
const anyChoice = AppStrings.filterAny;

const _monthKeys = [
  AppStrings.monthJan,
  AppStrings.monthFeb,
  AppStrings.monthMar,
  AppStrings.monthApr,
  AppStrings.monthMay,
  AppStrings.monthJun,
  AppStrings.monthJul,
  AppStrings.monthAug,
  AppStrings.monthSep,
  AppStrings.monthOct,
  AppStrings.monthNov,
  AppStrings.monthDec,
];

/// A kind as it reads in the type tag: 'phrasal_verb' becomes "phrasal verb".
String kindLabel(String kind) => kind.replaceAll('_', ' ');

/// The foreground and fill colors of the tag for [kind].
(Color, Color) kindColors(String kind) => kind == 'word'
    ? (ColorManager.accentSoft, ColorManager.accentSoft.withValues(alpha: .14))
    : (ColorManager.expression, ColorManager.expression.withValues(alpha: .14));

/// The foreground and fill colors of the tag for [status].
(Color, Color) statusColors(String status) => switch (status) {
  'known' => (ColorManager.known, ColorManager.good.withValues(alpha: .18)),
  'learning' => (
    ColorManager.expression,
    ColorManager.expression.withValues(alpha: .16),
  ),
  _ => (ColorManager.muted, ColorManager.fillMax),
};

/// The day and month an entry was saved: "3 Oct".
String savedOn(DateTime savedAt) => tr(
  AppStrings.savedDate,
  values: {'day': savedAt.day, 'month': tr(_monthKeys[savedAt.month - 1])},
);
