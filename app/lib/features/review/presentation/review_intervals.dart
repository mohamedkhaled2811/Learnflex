import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/strings/translations.dart';

/// One grade button: the rating that is sent, its label, and its color.
typedef Grade = ({String rating, String label, Color color});

/// The grade buttons, in the order the digits and the row go: Again, Hard, Good,
/// Easy. The rating is the value the sidecar takes and never changes; the label
/// is the interface's, so it is read when the row is built.
List<Grade> grades() => [
  (
    rating: 'again',
    label: tr(AppStrings.gradeAgain),
    color: ColorManager.again,
  ),
  (
    rating: 'hard',
    label: tr(AppStrings.gradeHard),
    color: ColorManager.expression,
  ),
  (rating: 'good', label: tr(AppStrings.gradeGood), color: ColorManager.good),
  (
    rating: 'easy',
    label: tr(AppStrings.gradeEasy),
    color: ColorManager.progress,
  ),
];

/// "10 min", "3 days": how long until a card comes back.
String interval(int seconds) {
  final m = (seconds / 60).round();
  if (m < 1) return tr(AppStrings.intervalUnderMinute);
  if (m < 60) return tr(AppStrings.intervalMinutes, values: {'n': m});
  final h = (m / 60).round();
  if (h < 24) return tr(AppStrings.intervalHours, values: {'n': h});
  final d = (h / 24).round();
  if (d < 60) {
    return trCount(d, AppStrings.intervalDayOne, AppStrings.intervalDays);
  }
  return tr(AppStrings.intervalMonths, values: {'n': (d / 30).round()});
}
