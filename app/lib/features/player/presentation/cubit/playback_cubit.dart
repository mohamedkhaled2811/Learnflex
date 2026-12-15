import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/media_probe.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/player/domain/repositories/player_preferences_repository.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/domain/usecases/replay_line.dart';
import 'package:learnflex/features/player/domain/usecases/save_position.dart';
import 'package:learnflex/features/player/domain/usecases/seek_by.dart';
import 'package:learnflex/features/player/presentation/cubit/playback_state.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// The open file and the engine playing it: opening one, registering it with
/// the sidecar, the offer to go on from where the learner stopped, saving that
/// position, and noticing when playback has frozen.
///
/// It owns the session and not the engine's moment-to-moment values. What the
/// timeline, the volume bar and the tracks menu show comes from
/// [VideoPlayerRepository] directly, so a position tick or a volume change
/// redraws one control instead of this state.
class PlaybackCubit extends AppCubit<PlaybackState> {
  PlaybackCubit(
    this._player,
    this._media,
    this._preferences,
    this._savePosition,
    this._seekBy,
    this._replay, {
    Duration every = saveEvery,
  }) : super(const PlaybackState()) {
    _pauses = _player.state.listen(_onEngineState);
    _errors = _player.errors.listen(_onEngineError);
    _ticker = Timer.periodic(every, (_) => _tick());
    unawaited(loadPreferences());
  }

  /// Playback is saved this often while it is playing, which is often enough
  /// that a crash costs a few seconds and rare enough to be free.
  static const saveEvery = Duration(seconds: 5);

  final VideoPlayerRepository _player;
  final MediaRepository _media;
  final PlayerPreferencesRepository _preferences;
  final SavePosition _savePosition;
  final SeekBy _seekBy;
  final ReplayLine _replay;

  late StreamSubscription<PlaybackSnapshot> _pauses;
  late final StreamSubscription<String> _errors;
  late final Timer _ticker;
  Duration? _lastPosition;

  /// Whether playback has been started for the open file in this visit, by
  /// playing it or by seeking in it. Until it has, no ordinary save is made:
  /// the engine sits at the start, and storing that would overwrite the spot
  /// the file was opened with.
  bool _watchingStarted = false;

  /// Which [open] the current file is, counting up each time a file is
  /// opened. Watching started is recorded against the open it belongs to, so
  /// an open still in flight neither loses a start made for its file nor
  /// carries the previous file's start into its own.
  int _generation = 0;
  int _watchingStartedGeneration = -1;

  /// Opens [request]'s file: the engine first, so the pre-watch screen has a
  /// frame behind it, then the sidecar, which playback never waits for.
  Future<void> open(PlayerRequest request) async {
    // The file being left is saved under the id it was opened with, before the
    // new one takes its place.
    unawaited(_save(state));
    final generation = ++_generation;
    final path = request.path;
    emit(PlaybackState(path: path, prewatch: request.prewatch));
    // The engine's state is listened to afresh for this file. A snapshot
    // queued for the file being left can still be delivered to the old
    // listening while the engine opens this one; the reset after that open
    // puts it behind this file either way, so a stale "playing" can neither
    // arm saves here nor read as a pause of this file.
    final stale = _pauses;
    _pauses = _player.state.listen(_onEngineState);
    // Cancelling unsubscribes at once; nothing waits on its completion.
    unawaited(stale.cancel());
    // mpv keeps its loop across files, so it is cleared rather than inherited.
    unawaited(_player.setLoop(LoopRange.none));
    await _player.open(path, play: false);
    _lastPosition = null;
    // A start made for this file while its engine was opening stands; any
    // other start belonged to the file being left, or to no file yet.
    if (generation == _generation && _watchingStartedGeneration != generation) {
      _watchingStarted = false;
      _wasPlaying = false;
    }
    await _register(request);
  }

  /// The learner pressed Start watching, or Skip quiz: the pre-watch screen is
  /// over and the film starts. An offer to resume still standing is taken the
  /// way pressing Resume takes it — the film goes on from the offered spot —
  /// so the prominent way into the film never loses the spot. With no offer
  /// standing, the film runs from where it is.
  Future<void> startWatching() async {
    if (state.resumeOffer != null) {
      await answerResume(true);
    } else {
      _noteWatchingStarted();
    }
    emit(state.copyWith(prewatch: false));
    await _player.play();
  }

  /// The learner answered the offer to resume: true goes on from the offered
  /// spot and saves it as the spot to return to; false starts over, clearing
  /// the saved spot at once.
  Future<void> answerResume(bool resume) async {
    final at = state.resumeOffer;
    if (at == null) return;
    emit(state.copyWith(resumeOffer: null));
    if (resume) {
      await seekWhenLoaded(at);
      await _saveSpot(at, SaveReason.resumed);
    } else {
      await _saveSpot(Duration.zero, SaveReason.cleared);
    }
  }

  /// The learner put the offer away without answering it. Nothing is saved:
  /// the offered spot stands in the sidecar until watching or seeking in this
  /// visit gives playback a spot of its own to save.
  void dismissResumeOffer() {
    if (state.resumeOffer == null) return;
    emit(state.copyWith(resumeOffer: null));
  }

  /// Watching has started for the open file: ordinary saves may follow
  /// playback from here. An offer still standing is left behind by a seek,
  /// which saves the spot it lands on in place of the offered one.
  void _noteWatchingStarted() {
    _watchingStarted = true;
    _watchingStartedGeneration = _generation;
    if (state.resumeOffer != null) {
      emit(state.copyWith(resumeOffer: null));
    }
  }

  /// Stops playback and saves, for the way back to the library.
  Future<void> pauseAndSave() async {
    await _player.pause();
    await saveNow();
  }

  /// Space: whatever the engine is doing, the other thing.
  Future<void> playOrPause() => _player.playOrPause();

  /// Stops playback without waiting to save. The pause is saved like any other:
  /// the engine's own state stream is what takes the save, not this call.
  Future<void> pause() => _player.pause();

  /// The arrow keys: five seconds either way (SPEC › Keyboard shortcuts). The
  /// spot landed on is saved, playing or paused: seeking is where the learner
  /// now is, answer to any offer still standing or not.
  Future<void> seekBy(Duration by) async {
    await _seekBy(by);
    _noteWatchingStarted();
    await saveNow();
  }

  /// Seeks to [to] and saves the spot landed on, as [seekBy] does.
  Future<void> seekTo(Duration to) async {
    await _player.seek(to);
    _noteWatchingStarted();
    await saveNow();
  }

  /// R and S: back to the line being heard, which is the one [cues] puts
  /// playback in, [offset] being how far the subtitles run ahead. Answers false
  /// when no line has been heard yet.
  bool replayLine({
    required List<Cue> cues,
    required Duration offset,
    bool slow = false,
  }) {
    final replayed = _replay(
      cues: cues,
      position: _player.positionNow,
      offset: offset,
      slow: slow,
    );
    if (replayed) {
      _noteWatchingStarted();
      unawaited(saveNow());
    }
    return replayed;
  }

  /// Saves where playback is now, under the file that is open.
  Future<void> saveNow() => _save(state);

  /// The learner has read the error about this file.
  void dismissError() => emit(state.copyWith(errorDismissed: true));

  void togglePauseOnUnknown() {
    final next = state.preferences.copyWith(
      pauseOnUnknown: !state.preferences.pauseOnUnknown,
    );
    emit(state.copyWith(preferences: next));
    unawaited(
      _preferences.save(pauseOnUnknown: next.pauseOnUnknown).then(_reportSave),
    );
  }

  void setWhisperModel(String size) {
    emit(
      state.copyWith(
        preferences: state.preferences.copyWith(whisperModel: size),
      ),
    );
    unawaited(_preferences.save(whisperModel: size).then(_reportSave));
  }

  /// Reads the player's own settings. A sidecar that will not answer leaves the
  /// defaults standing rather than stopping the player.
  Future<void> loadPreferences() async {
    final result = await _preferences.load();
    if (isClosed) return;
    switch (result) {
      case Left(value: final failure):
        debugPrint('settings: ${failure.message}');
      case Right(value: final loaded):
        emit(state.copyWith(preferences: loaded));
    }
  }

  /// Seeks once the engine has read the file: a seek before that is lost.
  Future<void> seekWhenLoaded(Duration to) async {
    if (!_player.now.hasDuration) {
      await _player.state.firstWhere((snapshot) => snapshot.hasDuration);
    }
    await _player.seek(to);
    _noteWatchingStarted();
  }

  /// Tells the sidecar about the open file and answers what it knows about it.
  Future<void> _register(PlayerRequest request) async {
    final path = request.path;
    emit(state.copyWith(registering: true));
    final result = await _media.open(path);
    // Another file was opened while the sidecar was answering, or the screen is
    // gone: neither answer belongs to what is on screen.
    if (isClosed || state.path != path) return;
    switch (result) {
      case Left(value: final failure):
        debugPrint('media/open failed: ${failure.message}');
        emit(state.copyWith(registering: false));
      case Right(value: final session):
        emit(state.copyWith(session: session, registering: false));
        final start = request.resume;
        if (session.resumable && start == true) {
          await seekWhenLoaded(session.savedPosition);
        } else if (session.resumable && start == null && _watchingStarted) {
          // Watching already started for this file while the sidecar was
          // answering: the offered spot is gone to, not offered again over
          // the film already running.
          await seekWhenLoaded(session.savedPosition);
          await _saveSpot(session.savedPosition, SaveReason.resumed);
        } else if (session.resumable && start == null) {
          emit(state.copyWith(resumeOffer: session.savedPosition));
        } else if (start == false) {
          await _saveSpot(Duration.zero, SaveReason.cleared);
        }
        // The library can ask for a film to play at once, which is what opening
        // one from the library's Continue row does.
        if (start != null && !request.prewatch) unawaited(_player.play());
    }
  }

  void _onEngineState(PlaybackSnapshot snapshot) {
    // Becoming paused is what a save is taken on, apart from the tick: leaving
    // the screen, or the film ending, both pass through here.
    final was = _wasPlaying;
    _wasPlaying = snapshot.playing;
    if (snapshot.playing && state.resumeOffer != null) {
      // Playback starting is not an answer to the offer: the film goes on
      // from the offered spot instead of leaving it behind.
      unawaited(answerResume(true));
    } else if (snapshot.playing) {
      _noteWatchingStarted();
    }
    if (was && !snapshot.playing) unawaited(saveNow());
  }

  bool _wasPlaying = false;

  void _tick() {
    final engine = _player.now;
    if (!engine.playing) return;
    unawaited(saveNow());
    // A damaged file can make mpv warn and then sit at one spot for the rest of
    // the evening. Playing, not buffering, not finished, and the position
    // unmoved since the last tick: the learner is watching a frozen frame.
    final at = _player.positionNow;
    if (at == _lastPosition &&
        !engine.buffering &&
        !engine.completed &&
        state.error == null &&
        !state.errorDismissed) {
      emit(state.copyWith(error: StuckError(at)));
    }
    _lastPosition = at;
  }

  void _onEngineError(String text) {
    final path = state.path;
    if (path == null || state.error != null || state.errorDismissed) return;
    emit(state.copyWith(error: EngineError(text)));
    unawaited(_probe(path));
  }

  Future<void> _probe(String path) async {
    final result = await _media.probe(path);
    if (isClosed || state.path != path) return;
    switch (result) {
      case Left(value: final failure):
        emit(state.copyWith(probe: MediaProbe.unreadable(failure.message)));
      case Right(value: final probe):
        emit(state.copyWith(probe: probe));
    }
  }

  /// Saves where playback is now, as an ordinary watching save: held back
  /// until watching has started for the file [of] is, so the start the engine
  /// opened at never replaces the spot that file was opened with.
  Future<void> _save(PlaybackState of) async {
    final watchingStarted = _watchingStarted;
    final engine = _player.now;
    final saved = await _savePosition(
      mediaId: of.session?.mediaId,
      duration: engine.duration,
      position: _player.positionNow,
      reason: SaveReason.watching,
      watchingStarted: watchingStarted,
    );
    if (saved case Left(value: final failure)) {
      debugPrint('save position failed: ${failure.message}');
    }
  }

  /// Saves [spot] as the spot to return to, for the learner's explicit answer:
  /// the offered spot confirmed, or the start chosen over it.
  Future<void> _saveSpot(Duration spot, SaveReason reason) async {
    final saved = await _savePosition(
      mediaId: state.session?.mediaId,
      duration: _player.now.duration,
      position: spot,
      reason: reason,
      watchingStarted: _watchingStarted,
    );
    if (saved case Left(value: final failure)) {
      debugPrint('save position failed: ${failure.message}');
    }
  }

  void _reportSave(Result<Unit> result) {
    if (result case Left(value: final failure)) {
      debugPrint('save setting failed: ${failure.message}');
    }
  }

  @override
  Future<void> close() async {
    _ticker.cancel();
    _replay.stopSlowReplay();
    await _pauses.cancel();
    await _errors.cancel();
    await saveNow();
    return super.close();
  }
}
