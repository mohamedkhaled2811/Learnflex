/// What the app writes into the directory it owns on disk:
/// `getApplicationSupportDirectory()`, which it also passes to the sidecar as
/// `--data-dir`, so both processes agree on where the data lives.
///
/// These are names inside that directory, not finished paths, and no resolver
/// joins them: only the sidecar opens these files, from the data directory it
/// was given.
abstract final class AppDataPath {
  /// The sidecar's database. It is created and migrated before the sidecar
  /// starts serving.
  static const database = 'learnflex.sqlite';

  /// The speech-recognition model cache, filled on the first transcription and
  /// read from disk (offline) on every load after that.
  static const whisper = 'whisper';

  /// The library's stills, taken by the sidecar from the videos themselves
  /// and handed to the app by path.
  static const thumbnails = 'thumbnails';
}
