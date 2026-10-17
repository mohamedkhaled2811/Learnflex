import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';

/// What leaves this computer when [host] is another machine: the subtitle text
/// and the learner's questions, never the film.
class RemoteProviderNotice extends StatelessWidget {
  const RemoteProviderNotice({super.key, required this.host});

  final String host;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppScale.s12),
    decoration: BoxDecoration(
      color: ColorManager.expression.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(AppRadii.notice),
    ),
    child: Text(context.l10n.privacyNotice(host)),
  );
}
