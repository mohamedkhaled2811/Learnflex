import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_state.dart';
import 'package:learnflex/features/word_cards/presentation/cubit/deck_cubit.dart';
import 'package:learnflex/features/word_cards/presentation/cubit/deck_state.dart';

/// Puts the deck and the speech recognition in the tree below, when they are
/// there at all, and reports what they say: the recognition's progress and new
/// track, and every deck change, which the screen draws its timeline markers
/// from.
///
/// The deck belongs to one subtitle source and the recognition to one file, so
/// neither is there before a file is open and both are gone when it closes.
/// This is the one place that knows they come and go together, and the one
/// place that has to cope with there being nothing to put in the tree.
class DeckAndTranscription extends StatelessWidget {
  const DeckAndTranscription({
    super.key,
    required this.deck,
    required this.transcription,
    required this.onTranscribed,
    required this.onProgress,
    required this.onDeckChanged,
    required this.child,
  });

  final DeckCubit? deck;
  final TranscriptionCubit? transcription;

  /// The recognition made a track, which is loaded as the main line.
  final ValueChanged<SubtitleSource> onTranscribed;

  /// What the recognition is doing, or why it could not. The words are the
  /// reader's, so they are written where they can be read from.
  final ValueChanged<TranscriptionState> onProgress;

  /// The deck changed: whatever the screen draws from it — the timeline's
  /// markers — is read again.
  final VoidCallback onDeckChanged;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final transcription = this.transcription;
    // Nothing to give, so nothing to wrap. This is drawn before a file is open,
    // and MultiBlocProvider refuses an empty list of providers.
    if (deck == null && transcription == null) return child;

    Widget scope = child;
    if (deck != null) {
      scope = BlocListener<DeckCubit, DeckState>(
        listener: (_, _) => onDeckChanged(),
        child: scope,
      );
    }
    if (transcription != null) {
      scope = MultiBlocListener(
        listeners: [
          // A finished track is the one thing here that changes the screen's
          // shape, and it happens once per recognition — the track is loaded
          // again even when the recognition made the same one as before.
          BlocListener<TranscriptionCubit, TranscriptionState>(
            listenWhen: (before, after) => !before.finished && after.finished,
            listener: (_, state) {
              if (state.source case final source?) onTranscribed(source);
            },
          ),
          BlocListener<TranscriptionCubit, TranscriptionState>(
            listenWhen: (before, after) => before != after,
            listener: (_, state) => onProgress(state),
          ),
        ],
        child: scope,
      );
    }

    return MultiBlocProvider(
      providers: [
        if (deck case final d?) BlocProvider<DeckCubit>.value(value: d),
        if (transcription case final t?)
          BlocProvider<TranscriptionCubit>.value(value: t),
      ],
      child: scope,
    );
  }
}
