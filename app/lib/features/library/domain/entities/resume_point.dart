import 'package:equatable/equatable.dart';

/// A word or expression heard soon after the saved position.
class UpcomingWord extends Equatable {
  const UpcomingWord({
    required this.term,
    required this.translation,
    required this.type,
    required this.at,
  });

  final String term;
  final String translation;

  /// "word", or the kind of expression it is.
  final String type;

  /// Where it is heard, in player time.
  final Duration at;

  bool get isExpression => type != 'word';

  @override
  List<Object?> get props => [term, translation, type, at];
}

/// The video the learner was watching last in a folder, and the first new
/// words waiting after where they stopped.
class ResumePoint extends Equatable {
  const ResumePoint({
    required this.path,
    this.minutes = 0,
    this.count = 0,
    this.words = const [],
  });

  final String path;

  /// How far ahead [count] looks.
  final int minutes;

  /// New words heard within [minutes]; [words] holds the first few.
  final int count;
  final List<UpcomingWord> words;

  @override
  List<Object?> get props => [path, minutes, count, words];
}
