import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/library/domain/entities/library_folder.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// The folders of videos the learner browses, as the sidecar sees them.
abstract interface class LibraryRepository {
  /// The folder at [path], remembered for the next launch; without [path], the
  /// folder shown last. A null value means no folder was shown yet or it is
  /// gone.
  Future<Result<LibraryFolder?>> folder([String? path]);

  /// The AI provider's preset and whether it runs on another machine.
  Future<Result<({ProviderPreset preset, bool remote})>> provider();
}
