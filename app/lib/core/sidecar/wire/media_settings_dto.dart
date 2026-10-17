/// `GET /settings` and `PUT /settings`: the sidecar's settings store.
///
/// One answer, read by four features and two screens, so it is named once here
/// rather than indexed by each of them. It lives in `core/` because nothing it
/// produces is a feature's value type — it is settings, and every feature reads
/// the ones it needs.
///
/// Only the keys the app reads are held. The sidecar's defaults run to a dozen
/// more (`timeout_analysis`, `max_parallel_remote`, `last_folder`, the
/// temperatures), and a field nobody reads is a thing to keep in sync rather
/// than a fact about the answer.
class MediaSettingsDto {
  const MediaSettingsDto({
    required this.preset,
    required this.baseUrl,
    required this.analysisModel,
    required this.chatModel,
    required this.apiKeySet,
    required this.remote,
    required this.pauseOnUnknown,
    required this.whisperModel,
    required this.uiLanguage,
  });

  factory MediaSettingsDto.fromJson(Map<String, dynamic> json) =>
      MediaSettingsDto(
        // A preset only fills in the base URL; the name is the app's to show.
        preset: json['preset'] as String,
        baseUrl: json['base_url'] as String,
        // Empty means "the same model as the analysis", which is how the
        // sidecar spells it.
        analysisModel: json['analysis_model'] as String,
        chatModel: json['chat_model'] as String,
        // Whether a key is stored in the OS keychain. The key itself is never
        // on the wire — the sidecar only says yes or no.
        apiKeySet: json['api_key_set'] as bool,
        // Whether the base URL points at another machine, which is what the
        // "your film and your words leave this computer" notice is drawn from.
        remote: json['remote'] as bool,
        pauseOnUnknown: json['pause_on_unknown'] == true,
        whisperModel: json['whisper_model'] as String,
        uiLanguage: json['ui_language'] as String,
      );

  final String preset;
  final String baseUrl;
  final String analysisModel;

  /// Empty when chat uses the analysis model.
  final String chatModel;

  final bool apiKeySet;
  final bool remote;
  final bool pauseOnUnknown;

  /// small, medium or large-v3.
  final String whisperModel;

  /// The language the interface is drawn in. A learner's own languages are on
  /// the profile, not here — a device preference is not a profile's.
  final String uiLanguage;
}
