import 'package:equatable/equatable.dart';

/// What a server said when the app asked it for its models, and what it said
/// about the one model that was named.
///
/// A test that came back and a test that failed are both answers: the dialog
/// shows the reason next to the models and stays open either way.
class ConnectionTest extends Equatable {
  const ConnectionTest({
    required this.ok,
    this.models = const [],
    this.mode,
    this.hint,
    this.error,
  });

  /// Whether the server answered and, with a model named, whether it can be
  /// relied on to reply in JSON.
  final bool ok;

  /// The models the server offers.
  final List<String> models;

  /// The JSON mode the named model works in, which the sidecar has just stored
  /// for next time. Set only when a model was named.
  final String? mode;

  /// What to do about it, when there is something to do: `ollama pull <model>`
  /// for a model the server has not fetched yet.
  final String? hint;

  /// Why the server could not answer. Unset when [ok] is true.
  final String? error;

  @override
  List<Object?> get props => [ok, models, mode, hint, error];
}
