import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';

/// One grade button: the rating that is sent, its label, and its color.
typedef Grade = ({String rating, String label, Color color});

const grades = <Grade>[
  (rating: 'again', label: 'Again', color: ColorManager.again),
  (rating: 'hard', label: 'Hard', color: ColorManager.expression),
  (rating: 'good', label: 'Good', color: ColorManager.good),
  (rating: 'easy', label: 'Easy', color: ColorManager.progress),
];

/// "10 min", "3 days": how long until a card comes back.
String interval(int seconds) {
  final m = (seconds / 60).round();
  if (m < 1) return '<1 min';
  if (m < 60) return '$m min';
  final h = (m / 60).round();
  if (h < 24) return '$h h';
  final d = (h / 24).round();
  if (d < 60) return d == 1 ? '1 day' : '$d days';
  return '${(d / 30).round()} mo';
}
