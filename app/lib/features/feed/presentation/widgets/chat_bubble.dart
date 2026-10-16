import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/utils/text_direction.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/chat/domain/entities/chat_message.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';
import 'package:learnflex/features/feed/presentation/feed_labels.dart';

/// One line of the conversation, the learner's own on the right and the answer
/// on the left. A question carries what it was about under it, in the
/// interface's own words. An answer that is still being written shows an
/// ellipsis until its first piece, and is drawn right to left when it starts in
/// Arabic.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.entry});

  final ChatEntry entry;

  @override
  Widget build(BuildContext context) {
    final message = entry.message;
    final mine = message.role == ChatRole.user;
    final text = switch (entry.askingAbout) {
      final AskAbout about =>
        '${message.text}\n(${aboutLabel(context.l10n, about)})',
      null => message.text,
    };
    final rtl = isRtlText(text);
    final style = rtl
        ? AppTextStyles.arabic.copyWith(
            fontSize: AppFontSize.s17,
            height: AppLineHeight.loose,
          )
        : AppTextStyles.sized(AppFontSize.s15, height: AppLineHeight.base);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: AppSize.chatBubbleMaxWidth),
        padding: const EdgeInsets.symmetric(
          horizontal: AppScale.s14,
          vertical: AppScale.s10,
        ),
        decoration: BoxDecoration(
          color: mine
              ? ColorManager.accent.withValues(alpha: .35)
              : ColorManager.fill,
          borderRadius: BorderRadius.circular(AppRadii.bubble),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (text.isEmpty && entry.streaming)
              Text('…', style: AppTextStyles.mutedAt(AppFontSize.s18))
            else
              SelectableText(
                text,
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                style: style,
              ),
            if (entry.error case final String error)
              Padding(
                padding: const EdgeInsets.only(top: AppScale.s6),
                child: Text(error, style: AppTextStyles.error),
              ),
          ],
        ),
      ),
    );
  }
}
