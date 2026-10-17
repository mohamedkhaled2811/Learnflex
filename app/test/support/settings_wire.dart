/// A complete `GET /settings` answer.
///
/// The sidecar merges its defaults into whatever was saved, so every key is
/// always on the wire — a test that stubs this endpoint with one field is
/// stubbing an answer the sidecar cannot send, and it hides what a reader of
/// that setting has to have been told.
Map<String, dynamic> settingsWire({
  String preset = 'ollama',
  String baseUrl = 'http://localhost:11434/v1',
  String analysisModel = '',
  String chatModel = '',
  bool apiKeySet = false,
  bool remote = false,
  bool pauseOnUnknown = false,
  String whisperModel = 'small',
  String uiLanguage = 'en',
}) => {
  'preset': preset,
  'base_url': baseUrl,
  'analysis_model': analysisModel,
  'chat_model': chatModel,
  'api_key_set': apiKeySet,
  'remote': remote,
  'pause_on_unknown': pauseOnUnknown,
  'whisper_model': whisperModel,
  'ui_language': uiLanguage,
};
