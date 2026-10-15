/// The durations of the app's transitions. A widget that animates takes one of
/// these instead of a length of its own, so two movements meant to feel alike
/// stay the same length.
///
/// A timer is not here. How long a behaviour waits — for a keystroke, an
/// autosave, a reply — is a property of that behaviour, and stays with it.
abstract final class AppMotion {
  /// A fade, a hover, a control arriving: quick enough to feel immediate, slow
  /// enough to be seen.
  static const quick = Duration(milliseconds: 200);
}
