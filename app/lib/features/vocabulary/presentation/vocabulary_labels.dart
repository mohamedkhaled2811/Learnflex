import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';

/// The status filter's choices; null is "any".
Map<String?, String> statusFilters(AppLocalizations l10n) => {
  null: l10n.statusAll,
  'learning': l10n.statusLearning,
  'known': l10n.statusKnown,
  'unknown': l10n.statusUnknown,
};

/// The sort menu's choices, keyed by the sort names the API takes.
Map<String, String> sortFilters(AppLocalizations l10n) => {
  VocabularySort.newest: l10n.sortNewest,
  VocabularySort.oldest: l10n.sortOldest,
  VocabularySort.az: l10n.sortAz,
  VocabularySort.due: l10n.sortDue,
};

/// The "Added" menu's choices: saved within this many days, or any time.
Map<int?, String> addedFilters(AppLocalizations l10n) => {
  null: l10n.addedAnyTime,
  7: l10n.addedLastWeek,
  30: l10n.addedLastMonth,
};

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

/// The month an entry was saved in, as the interface names it.
String _month(AppLocalizations l10n, int month) => switch (month) {
  1 => l10n.monthJan,
  2 => l10n.monthFeb,
  3 => l10n.monthMar,
  4 => l10n.monthApr,
  5 => l10n.monthMay,
  6 => l10n.monthJun,
  7 => l10n.monthJul,
  8 => l10n.monthAug,
  9 => l10n.monthSep,
  10 => l10n.monthOct,
  11 => l10n.monthNov,
  _ => l10n.monthDec,
};

/// The day and month an entry was saved: "3 Oct".
String savedOn(AppLocalizations l10n, DateTime savedAt) =>
    l10n.savedDate(savedAt.day, _month(l10n, savedAt.month));
