import 'dart:convert';

/// How many of the most common words a new profile marks known, by level
/// (wordfreq rank). The keys are the levels a learner can pick, in order.
const knownWordsByLevel = {
  'A1': 0,
  'A2': 1000,
  'B1': 2000,
  'B2': 4000,
  'C1': 8000,
  'C2': 15000,
};

/// The words in [text], one per line, each line split on commas. When
/// [firstColumn] is set, only the text before the first comma or semicolon of
/// each line is kept, which is what a CSV file's first column holds.
List<String> wordsFrom(String text, {bool firstColumn = false}) => [
  for (final line in const LineSplitter().convert(text))
    for (final w
        in firstColumn ? [line.split(RegExp('[,;\t]')).first] : line.split(','))
      if (w.trim().isNotEmpty) w.trim(),
];
