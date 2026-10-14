import 'package:learnflex/core/strings/l10n.dart';

/// The language the interface is drawn in, as the sidecar remembers it.
///
/// This is the interface's own language, not a learner's: `Languages` holds the
/// one they are learning and the one they are told in.
abstract interface class InterfaceLanguageRepository {
  /// The saved code, or [defaultLanguage] when nothing was saved or the saved
  /// code is a language the app does not write.
  Future<String> load();

  /// Remembers [code] for the next launch.
  Future<void> save(String code);
}
