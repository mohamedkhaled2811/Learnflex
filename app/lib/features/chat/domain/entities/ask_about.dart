import 'package:equatable/equatable.dart';

/// What a question is about: the words the learner picked in the subtitles, or a card's term, and
/// the line they were heard in.
///
/// Two sentences come out of this and they are not the same sentence. The chip over the ask box and
/// the line under the question in the feed are the interface's own — `presentation/feed_labels.dart`
/// words them in whatever language the learner reads the app in. [selection] is the model's, and it
/// is what the sidecar puts in front of the question. A prompt is not a place for translated copy:
/// a learner who changed the interface language would otherwise change what the model is told, and
/// `sidecar/services/prompts/tutor.txt` names the learner's and the film's languages and nothing
/// else.
class AskAbout extends Equatable {
  const AskAbout({required this.words, required this.line});

  final String words;
  final String line;

  /// What the model is told the question is about, in the shape
  /// `sidecar/services/tutor/tutor_prompt.py` puts in front of the question. Always
  /// English, whatever the interface is drawn in.
  String get selection => '$words — in "$line"';

  @override
  List<Object?> get props => [words, line];
}
