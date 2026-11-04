import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/library/domain/entities/media_library.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

/// The videos the learner browses, as the sidecar sees them.
abstract interface class LibraryRepository {
  /// Every video under the folders the learner added, the folders themselves,
  /// and the video to resume. The folders are rescanned on every read, so files
  /// added while the app was closed are included.
  Future<Result<MediaLibrary>> library();

  /// The AI provider's preset and whether it runs on another machine.
  Future<Result<({ProviderPreset preset, bool remote})>> provider();
}
