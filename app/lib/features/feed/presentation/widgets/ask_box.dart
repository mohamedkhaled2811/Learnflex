import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';

/// The question box at the bottom of the panel. [about] is the text the next
/// question is about (selected words or a card), shown as a removable chip.
class AskBox extends StatelessWidget {
  const AskBox({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.about,
    required this.busy,
    required this.onSend,
    required this.onClearAbout,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String? about;

  /// Whether an answer is being written; the button is drawn as unavailable
  /// until it is done.
  final bool busy;

  final VoidCallback onSend;
  final VoidCallback onClearAbout;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (about != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppScale.s8),
            child: InputChip(
              label: Text(
                context.l10n.aboutScene(about!),
                overflow: TextOverflow.ellipsis,
              ),
              onDeleted: onClearAbout,
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(
            AppScale.s18,
            AppScale.s4,
            AppScale.s4,
            AppScale.s4,
          ),
          decoration: BoxDecoration(
            color: ColorManager.fillStrong,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  onSubmitted: (_) {
                    onSend();
                    focusNode.requestFocus(); // Enter unfocuses; stay for the follow-up
                  },
                  style: AppTextStyles.sized(
                    AppFontSize.s15,
                    color: ColorManager.white,
                  ),
                  decoration: InputDecoration(
                    hintText: context.l10n.askAboutScene,
                    hintStyle: AppTextStyles.muted,
                    border: AppBorders.none,
                  ),
                ),
              ),
              CtlButton(
                label: context.l10n.send,
                onPressed: busy ? () {} : onSend,
                background: busy ? ColorManager.muted : ColorManager.accent,
                child: const Icon(
                  AppIcons.arrowForward,
                  size: AppScale.s18,
                  color: ColorManager.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
