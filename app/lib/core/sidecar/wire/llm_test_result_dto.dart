/// `POST /llm/test`: what the server said when the app asked to talk to it.
///
/// Four answers come back under one shape, and which one it is decides what the
/// settings dialog draws — so they are told apart here rather than by each place
/// that reads the keys.
library;

/// Whether the server answered, and what it said.
class LlmTestResultDto {
  const LlmTestResultDto({
    required this.ok,
    this.models = const [],
    this.hint,
    this.error,
    this.mode,
  });

  factory LlmTestResultDto.fromJson(Map<String, dynamic> json) =>
      LlmTestResultDto(
        ok: json['ok'] as bool,
        // Absent when the request itself failed, so the model list is empty
        // rather than a cast that throws on the way to saying "no models".
        models: switch (json['models']) {
          final List models => models.cast<String>(),
          _ => const [],
        },
        hint: json['hint'] as String?,
        error: json['error'] as String?,
        // The JSON mode that works with this model, which the sidecar has just
        // stored for next time. Only sent when a model was named.
        mode: json['mode'] as String?,
      );

  /// Whether the server answered and, if a model was named, whether it can be
  /// relied on to reply in JSON.
  final bool ok;

  /// The models the server offers.
  final List<String> models;

  /// What to do about it, when there is something to do: `ollama pull <model>`
  /// for a model Ollama has not fetched yet.
  final String? hint;

  /// Why it could not answer. Not set when [ok] is true.
  final String? error;

  /// The JSON mode this model works in, saved by the sidecar for next time.
  final String? mode;
}