import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_state.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_cubit.dart';
import 'package:learnflex/features/feed/presentation/cubit/feed_state.dart';
import 'package:learnflex/features/feed/presentation/widgets/ask_box.dart';
import 'package:learnflex/features/feed/presentation/widgets/feed_list.dart';

/// The side panel: the stream, and the box the learner asks in.
///
/// It is where the feed and the answer meet. The answer is written by
/// [ChatCubit] and belongs in the feed, which is the learner's one stream; this
/// panel copies each piece of it into the entry waiting for it, so neither cubit
/// has to know the other exists.
///
/// Shut, it is the bar that opens it: its title and its toggle, in the same
/// corner the open panel keeps them in.
class FeedPanel extends StatefulWidget {
  const FeedPanel({super.key, required this.actions, required this.onAsk});

  /// What an entry does, which the panel cannot do for itself: replaying a line,
  /// saving a card and marking a word known are the player's.
  final FeedActions actions;

  /// Asks [question] about the open file. The box and the clearing of it are
  /// the panel's; the media session, and how far playback has got, are not.
  final void Function(String question) onAsk;

  @override
  State<FeedPanel> createState() => _FeedPanelState();
}

class _FeedPanelState extends State<FeedPanel> {
  final _scroll = ScrollController();
  final _ask = TextEditingController();
  final _askFocus = FocusNode();

  /// How far back from the end the reader may be and still be followed. Above
  /// it they have scrolled up to read something, and the feed stops moving.
  static const _stickThreshold = 40;

  /// The last [FeedState.focusRequest] put into the ask box, so a redraw that
  /// did not ask for the focus does not take it.
  int _focusedAt = 0;

  @override
  void dispose() {
    _scroll.dispose();
    _ask.dispose();
    _askFocus.dispose();
    super.dispose();
  }

  /// Keeps the feed at its newest entry unless the reader has scrolled away from
  /// it, which is what the feed has always done.
  void _follow() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.pixels < position.maxScrollExtent - _stickThreshold) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  /// Puts the caret in the ask box when something asked for it. The box may not
  /// have been built when the request was made, so the focus waits for the frame
  /// that builds it.
  void _focusAskBox(FeedState feed) {
    if (feed.focusRequest == _focusedAt) return;
    _focusedAt = feed.focusRequest;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _askFocus.requestFocus();
    });
  }

  void _send() {
    final question = _ask.text.trim();
    // An answer is still coming: the question is not lost, it waits in the box
    // for the bubble to be free.
    if (question.isEmpty || context.read<ChatCubit>().state.isAsking) return;
    setState(_ask.clear);
    widget.onAsk(question);
  }

  /// Writes the answer into the entry waiting for it. An answer that has stopped
  /// is written once more, whole, and is no longer streaming.
  void _writeAnswer(ChatState chat) => context.read<FeedCubit>().updateAnswer(
    text: chat.answer,
    error: chat.error,
    streaming: chat.isAsking,
  );

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChatCubit, ChatState>(
      listenWhen: (was, now) =>
          was.isAsking != now.isAsking ||
          was.answer != now.answer ||
          was.error != now.error,
      listener: (context, chat) => _writeAnswer(chat),
      builder: (context, chat) => BlocBuilder<FeedCubit, FeedState>(
        builder: (context, feed) {
          _follow();
          _focusAskBox(feed);
          final panel = context.read<FeedCubit>();
          final open = feed.panelOpen;
          final header = Row(
            mainAxisSize: open ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Text(
                context.l10n.panelFeed,
                style: AppTextStyles.semiBold(
                  size: AppFontSize.s16,
                  color: ColorManager.muted,
                ),
              ),
              if (open) const Spacer() else const SizedBox(width: AppScale.s14),
              CtlButton(
                label: open ? context.l10n.hidePanel : context.l10n.showPanel,
                onPressed: panel.togglePanel,
                child: Icon(open ? AppIcons.forward : AppIcons.back),
              ),
            ],
          );
          return GlassPanel(
            padding: const EdgeInsets.all(AppScale.s16),
            child: open
                ? Column(
                    children: [
                      header,
                      const SizedBox(height: AppScale.s14),
                      Expanded(
                        child: FeedList(
                          entries: feed.entries,
                          actions: widget.actions,
                          controller: _scroll,
                        ),
                      ),
                      const SizedBox(height: AppScale.s14),
                      AskBox(
                        controller: _ask,
                        focusNode: _askFocus,
                        about: feed.about,
                        busy: chat.isAsking,
                        onSend: _send,
                        onClearAbout: panel.clearAbout,
                      ),
                    ],
                  )
                : header,
          );
        },
      ),
    );
  }
}
