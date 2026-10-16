import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/feed/domain/entities/feed_entry.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';

/// The panel: everything it has to say, and everything the learner has asked of
/// it.
class FeedState extends Equatable {
  const FeedState({
    this.entries = const [],
    this.tab = FeedTab.feed,
    this.selected = const {},
    this.about,
    this.panelOpen = true,
    this.focusRequest = 0,
  });

  /// The one chronological stream, oldest first. Only ever appended to, so an
  /// entry's place in the list is what addresses it while it is being made.
  final List<FeedEntry> entries;

  final FeedTab tab;

  /// The words shift+clicked in the subtitles, by where each one sits.
  final Map<WordRef, ({Cue cue, String word})> selected;

  /// What the next question is about — the picked words, or a card's term, and
  /// the line they were heard in. The chip over the ask box is drawn from it by
  /// `feed_labels.dart`; what the model is told is `AskAbout.selection`.
  final AskAbout? about;

  final bool panelOpen;

  /// Bumped whenever the ask box should take the focus. A counter and not a
  /// bool, because asking twice in a row has to focus it twice, and the box may
  /// not have been built when the first request was made.
  final int focusRequest;

  /// The picked words in reading order, which is the order [WordRef] puts them
  /// in.
  List<({Cue cue, String word})> get pickedWords => [
    for (final ref in selected.keys.toList()..sort()) selected[ref]!,
  ];

  FeedState copyWith({
    List<FeedEntry>? entries,
    FeedTab? tab,
    Map<WordRef, ({Cue cue, String word})>? selected,
    Object? about = unset,
    bool? panelOpen,
    int? focusRequest,
  }) => FeedState(
    entries: entries ?? this.entries,
    tab: tab ?? this.tab,
    selected: selected ?? this.selected,
    about: identical(about, unset) ? this.about : about as AskAbout?,
    panelOpen: panelOpen ?? this.panelOpen,
    focusRequest: focusRequest ?? this.focusRequest,
  );

  @override
  List<Object?> get props => [
    entries,
    tab,
    selected,
    about,
    panelOpen,
    focusRequest,
  ];
}
