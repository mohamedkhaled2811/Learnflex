import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/utils/text_direction.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// The panel's one chronological stream of word cards and chat messages.
sealed class FeedItem {}

class CardItem extends FeedItem {
  CardItem(this.cue, this.word, {this.card});

  final Cue cue;
  final String word;
  Map<String, dynamic>? card;
  String? error;
}

/// A later occurrence of a card already in the feed: a small chip, not the full card.
class SeenItem extends FeedItem {
  SeenItem(this.cue, this.term);

  final Cue cue;
  final String term;
}

class SeenChip extends StatelessWidget {
  const SeenChip({super.key, required this.item, required this.onReplay});

  final SeenItem item;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: ActionChip(
      avatar: const Icon(
        AppIcons.history,
        size: AppScale.s16,
        color: ColorManager.muted,
      ),
      label: Text(
        context.l10n.seenAgain(
          item.term.replaceAll('\n', ' '),
          clock(item.cue.start),
        ),
        style: AppTextStyles.sized(AppFontSize.s13, color: ColorManager.text),
      ),
      tooltip: context.l10n.replayLine,
      onPressed: onReplay,
      backgroundColor: ColorManager.fill,
      side: AppBorders.stroke(ColorManager.accentSoft.withValues(alpha: .4)),
      shape: AppBorders.stadium,
    ),
  );
}

class ChatItem extends FeedItem {
  ChatItem(this.role, this.text, {this.streaming = false});

  final String role; // 'user' | 'assistant'
  String text;
  bool streaming;
  String? error;
}

class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.item});

  final ChatItem item;

  @override
  Widget build(BuildContext context) {
    final mine = item.role == 'user';
    final rtl = isRtlText(item.text);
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
            if (item.text.isEmpty && item.streaming)
              Text('…', style: AppTextStyles.mutedAt(AppFontSize.s18))
            else
              SelectableText(
                item.text,
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                style: style,
              ),
            if (item.error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppScale.s6),
                child: Text(item.error!, style: AppTextStyles.error),
              ),
          ],
        ),
      ),
    );
  }
}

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
