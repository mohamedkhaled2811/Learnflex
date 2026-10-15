/// The app's destinations by name, and the shape of a route's argument.
///
/// This is the vocabulary a screen uses to push another: the names and the
/// argument types, with no knowledge of the screens behind them. It lives in
/// `core/` because features name a route — the library opens the vocabulary and
/// the review — and core imports no feature. The generator that turns a name
/// into a screen is the composition root in `lib/routes_manager.dart`.
abstract final class Routes {
  /// The library is the home screen, not a route, so only the screens it opens
  /// are named.
  static const player = '/player';
  static const vocabulary = '/vocabulary';
  static const review = '/review';
}

/// What the player route is asked to play: the file; `resume` true to go on
/// from the saved position, false to start over, null to ask; `prewatch` false
/// to skip the pre-watch screen and play at once.
typedef PlayerRequest = ({String path, bool? resume, bool prewatch});
