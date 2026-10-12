// Small guards for asynchronous UI work: which run is current, and one request per key.

/// Tells one run of an action from a newer run of the same action.
///
/// Reopening the *same* file must still invalidate the previous open's in-flight work, and comparing
/// the path cannot do that because the path is identical. `open()` for each action hands out a token;
/// async continuations compare it with [isCurrent] before touching state.
class OpenGeneration {
  int _current = 0;

  /// The newest token, for callers that act outside a specific run (a menu pick, say).
  int get current => _current;

  /// Starts a new generation and returns its token.
  int next() => ++_current;

  /// Whether [token] is still the newest generation.
  bool isCurrent(int token) => token == _current;
}

/// Coalesces concurrent loads that share a key.
///
/// A second call while the first is still pending joins the first request instead of starting a
/// duplicate one — repeated taps on a word or a retry must not fan out into parallel requests.
class InFlight<K, V> {
  final _pending = <K, Future<V>>{};

  /// Requests still in flight; for tests and diagnostics.
  int get length => _pending.length;

  /// Runs [load] for [key], or joins the one already running for it.
  Future<V> run(K key, Future<V> Function() load) {
    final existing = _pending[key];
    if (existing != null) return existing;
    // The callback's body must not return the removed future, or whenComplete would await itself.
    final future = Future<V>.sync(load).whenComplete(() {
      _pending.remove(key);
    });
    _pending[key] = future;
    return future;
  }
}
