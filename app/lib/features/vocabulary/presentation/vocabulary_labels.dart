import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';

/// The status filter's choices; null is "any".
const statusFilters = <String?, String>{
  null: 'All',
  'learning': 'Learning',
  'known': 'Known',
  'unknown': 'Unknown',
};

/// The sort menu's choices, keyed by the sort names the API takes.
const sortFilters = <String, String>{
  VocabularySort.newest: 'newest',
  VocabularySort.oldest: 'oldest',
  VocabularySort.az: 'A–Z',
  VocabularySort.due: 'due for review',
};

/// The "Added" menu's choices: saved within this many days, or any time.
const addedFilters = <int?, String>{
  null: 'any time',
  7: 'last 7 days',
  30: 'last 30 days',
};

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// A kind as it reads in the type tag: 'phrasal_verb' becomes "phrasal verb".
String kindLabel(String kind) => kind.replaceAll('_', ' ');

/// The foreground and fill colors of the tag for [kind].
(Color, Color) kindColors(String kind) => kind == 'word'
    ? (ColorManager.accentSoft, ColorManager.accentSoft.withValues(alpha: .14))
    : (ColorManager.expression, ColorManager.expression.withValues(alpha: .14));

/// The foreground and fill colors of the tag for [status].
(Color, Color) statusColors(String status) => switch (status) {
  'known' => (
    const Color(0xFF6FD391),
    ColorManager.good.withValues(alpha: .18),
  ),
  'learning' => (
    ColorManager.expression,
    ColorManager.expression.withValues(alpha: .16),
  ),
  _ => (ColorManager.muted, Colors.white.withValues(alpha: .08)),
};

/// The day and month an entry was saved: "3 Oct".
String savedOn(DateTime savedAt) =>
    '${savedAt.day} ${_months[savedAt.month - 1]}';
