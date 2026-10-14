import 'package:learnflex/features/library/domain/entities/library_folder.dart';

/// The folders of videos the learner browses, as the sidecar sees them.
abstract interface class LibraryRepository {
  /// The folder at [path], remembered for the next launch; without [path], the
  /// folder shown last. Null when no folder was shown yet or it is gone.
  Future<LibraryFolder?> folder([String? path]);

  /// The AI provider's preset and whether it runs on another machine.
  Future<({String preset, bool remote})> provider();
}
