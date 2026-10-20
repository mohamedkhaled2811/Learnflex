import 'package:flutter/material.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';
import 'package:learnflex/features/feed/presentation/widgets/chat_bubble.dart';
import 'package:learnflex/features/feed/presentation/widgets/seen_chip.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/word_cards/presentation/widgets/word_card_view.dart';

/// What an entry in the feed does, where the panel is not: replaying a line,
/// making a card again, saving one, marking its word known and asking about it
/// all belong to the player, and drawing a card's native-language fields needs
/// the learner's own reading direction.
class FeedActions {
  const FeedActions({
    required this.onReplay,
    required this.onAskMore,
    required this.onRetry,
    required this.onAskAgain,
    required this.onSave,
    required this.onKnown,
    this.nativeRtl = false,
  });

  final void Function(Cue cue) onReplay;

  /// A question about this card's own term in its own line.
  final void Function(CardEntry entry) onAskMore;

  /// The card at a place in the feed could not be made; ask again.
  final void Function(int at) onRetry;

  /// The card at a place in the feed was not understood; make a clearer one.
  final void Function(int at) onAskAgain;

  final void Function(CardEntry entry) onSave;
  final void Function(String lemma) onKnown;

  /// Whether the learner's own language is written right to left.
  final bool nativeRtl;
}

/// The panel's stream, filtered by the tab, newest at the bottom. The list is
/// anchored at its bottom, so it opens on the newest entry and stays there as
/// entries arrive and grow. Empty until the learner clicks a word or asks
/// something.
class FeedList extends StatelessWidget {
  const FeedList({
    super.key,
    required this.entries,
    required this.tab,
    required this.actions,
  });

  final List<FeedEntry> entries;
  final FeedTab tab;
  final FeedActions actions;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return ListView(
        children: [Text(context.l10n.selectHint, style: AppTextStyles.muted)],
      );
    }
    return ListView(
      reverse: true,
      children: [
        for (final (at, entry) in entries.indexed)
          if (tab.takes(entry))
            Padding(
              key: ValueKey(at),
              padding: const EdgeInsets.only(bottom: AppScale.s12),
              child: switch (entry) {
                final CardEntry card => WordCardView(
                  cue: card.cue,
                  word: card.word,
                  card: card.card,
                  error: card.error,
                  nativeRtl: actions.nativeRtl,
                  saved: card.saved,
                  onReplay: () => actions.onReplay(card.cue),
                  onRetry: () => actions.onRetry(at),
                  onAskMore: () => actions.onAskMore(card),
                  onAskAgain: card.card?.translation == null
                      ? null
                      : () => actions.onAskAgain(at),
                  onSave: card.card == null ? null : () => actions.onSave(card),
                  onKnown: card.card == null
                      ? null
                      : () => actions.onKnown(card.card!.lemma),
                ),
                final SeenEntry seen => SeenChip(
                  entry: seen,
                  onReplay: () => actions.onReplay(seen.cue),
                ),
                final ChatEntry chat => ChatBubble(entry: chat),
              },
            ),
      ].reversed.toList(),
    );
  }
}
