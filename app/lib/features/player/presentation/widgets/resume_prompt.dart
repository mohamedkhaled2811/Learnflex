import 'package:flutter/material.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';

/// The offer to go on from where the learner stopped, over the pre-watch screen.
class ResumePrompt extends StatelessWidget {
  const ResumePrompt({super.key, required this.at, required this.onAnswer});

  /// The saved spot being offered.
  final Duration at;

  /// True to go on from [at], false to start the film over.
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) => GlassPanel(
    radius: AppRadii.control,
    padding: const EdgeInsets.fromLTRB(
      AppScale.s18,
      AppScale.s4,
      AppScale.s4,
      AppScale.s4,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.l10n.resumeQuestion(clock(at))),
        const SizedBox(width: AppScale.s8),
        TextButton(
          onPressed: () => onAnswer(true),
          child: Text(context.l10n.resume),
        ),
        CtlButton(
          label: context.l10n.startOver,
          onPressed: () => onAnswer(false),
          child: const Icon(AppIcons.close, size: AppScale.s18),
        ),
      ],
    ),
  );
}
