import 'package:flutter/material.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';

/// What to do about a model the server has not fetched, in the command that
/// fetches it, and a way to take the command with you.
///
/// The command is offered rather than run: copying it leaves the decision, and
/// the shell it runs in, to the reader. Where it goes is [onCopy]'s business,
/// not this widget's.
class ConnectionHint extends StatelessWidget {
  const ConnectionHint({super.key, required this.hint, required this.onCopy});

  final String hint;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: SelectableText(hint, style: AppTextStyles.mono)),
      CtlButton(
        label: context.l10n.copy,
        onPressed: onCopy,
        child: const Icon(AppIcons.copy, size: AppScale.s18),
      ),
    ],
  );
}
