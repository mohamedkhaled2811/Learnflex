import 'package:flutter/material.dart';

import 'glass.dart';
import 'subtitles.dart';
import 'theme.dart';

/// The panel's one chronological stream of word cards and chat messages.
sealed class FeedItem {}

class CardItem extends FeedItem {
  CardItem(this.cue, this.word, {this.card});

  final Cue cue;
  final String word;
  Map<String, dynamic>? card;
  String? error;
}

class ChatItem extends FeedItem {
  ChatItem(this.role, this.text, {this.streaming = false});

  final String role; // 'user' | 'assistant'
  String text;
  bool streaming;
  String? error;
}

/// True when the first letter is from a right-to-left script (Arabic, Hebrew, Persian…).
bool isRtlText(String s) {
  final first = RegExp(r'[A-Za-zÀ-ɏ֐-ࣿ]').firstMatch(s);
  return first != null && first[0]!.codeUnitAt(0) >= 0x0590;
}

class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.item});

  final ChatItem item;

  @override
  Widget build(BuildContext context) {
    final mine = item.role == 'user';
    final rtl = isRtlText(item.text);
    final style = rtl
        ? Tokens.arabic.copyWith(fontSize: 17, height: 1.55)
        : const TextStyle(fontSize: 15, height: 1.4);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine
              ? Tokens.accent.withValues(alpha: .35)
              : Colors.white.withValues(alpha: .06),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.text.isEmpty && item.streaming)
              const Text(
                '…',
                style: TextStyle(color: Tokens.muted, fontSize: 18),
              )
            else
              SelectableText(
                item.text,
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                style: style,
              ),
            if (item.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  item.error!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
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
            padding: const EdgeInsets.only(bottom: 8),
            child: InputChip(
              label: Text('About: $about', overflow: TextOverflow.ellipsis),
              onDeleted: onClearAbout,
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 4, 4, 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(999),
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
                  style: const TextStyle(fontSize: 15, color: Colors.white),
                  decoration: const InputDecoration(
                    hintText: 'Ask anything about this scene',
                    hintStyle: TextStyle(color: Tokens.muted),
                    border: InputBorder.none,
                  ),
                ),
              ),
              CtlButton(
                label: 'Send',
                onPressed: busy ? () {} : onSend,
                background: busy ? Tokens.muted : Tokens.accent,
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
