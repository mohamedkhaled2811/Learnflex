// Small guards for asynchronous UI work: one request per key.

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
