import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';

/// One grade button: the rating that is sent, its label, and its color.
typedef Grade = ({String rating, String label, Color color});

/// The grade buttons, in the order the digits and the row go: Again, Hard, Good,
/// Easy. The rating is the value the sidecar takes and never changes; the label
/// is the interface's, so it is read when the row is built.
List<Grade> grades(AppLocalizations l10n) => [
  (rating: 'again', label: l10n.gradeAgain, color: ColorManager.again),
  (rating: 'hard', label: l10n.gradeHard, color: ColorManager.expression),
  (rating: 'good', label: l10n.gradeGood, color: ColorManager.good),
  (rating: 'easy', label: l10n.gradeEasy, color: ColorManager.progress),
];

/// "10 min", "3 days": how long until a card comes back.
String interval(AppLocalizations l10n, int seconds) {
  final m = (seconds / 60).round();
  if (m < 1) return l10n.intervalUnderMinute;
  if (m < 60) return l10n.intervalMinutes(m);
  final h = (m / 60).round();
  if (h < 24) return l10n.intervalHours(h);
  final d = (h / 24).round();
  if (d < 60) return l10n.intervalDays(d);
  return l10n.intervalMonths((d / 30).round());
}
