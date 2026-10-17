import 'path_join.dart';

/// Where an export of the learner's words goes.
abstract final class ExportPath {
  /// The file name the CSV save dialog suggests.
  static const csvName = 'learnflex-vocabulary.csv';

  /// The folder of Obsidian notes, created inside the folder the learner picks.
  static const obsidianFolder = 'Learnflex';

  /// The folder the notes go in, inside the [directory] the learner picked.
  static String obsidianIn(String directory) =>
      joinPath(directory, obsidianFolder);
}
