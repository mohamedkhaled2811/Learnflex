import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';
import 'package:learnflex/features/subtitles/domain/usecases/pick_default_source.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';

/// The subtitles of the file being watched: which sources there are, which one
/// is the main line, which one is the second line, how far they run ahead of
/// the audio, and what the status line says.
///
/// [mediaId] is the open file the sidecar knows by. It is a parameter on the
/// methods that need it rather than a field, so nothing here caches a media
/// session it does not own.
class SubtitlesCubit extends Cubit<SubtitlesState> {
  SubtitlesCubit(this._subtitles, this._picker, this._pickDefault)
    : super(const SubtitlesState());

  final SubtitleRepository _subtitles;
  final SubtitleFilePicker _picker;
  final PickDefaultSource _pickDefault;

  /// One counter per line, moved when a load starts and re-read after the
  /// await, so a reply that arrives too late is dropped. They are not one
  /// counter: the two lines load at the same time, and a shared one would let
  /// the second line cancel the first line's reply in flight.
  int _mainRequest = 0;
  int _nativeRequest = 0;

  /// How long to wait before asking for the rest of a track that is still being
  /// read. A track inside the film arrives a stretch of the film at a time.
  static const pollEvery = Duration(milliseconds: 400);

  /// A new file: everything goes, except the two display toggles, which survive
  /// a switch the way they do today. Both counters move too, so whatever the
  /// last file's loads were about to answer is stale from here on.
  void clear() {
    ++_mainRequest;
    ++_nativeRequest;
    emit(SubtitlesState(showNative: state.showNative, blur: state.blur));
  }

  /// What the sidecar found for the open file, and the shift it had stored. The
  /// two default lines are [PickDefaultSource]'s answer and are then loaded.
  /// Answers the main line's cues, for whatever wants to follow them.
  Future<LoadedCues?> sourcesLoaded(
    List<SubtitleSource> sources, {
    required Duration offset,
    required String targetLang,
    required String nativeLang,
    String? mediaId,
  }) async {
    ++_mainRequest;
    ++_nativeRequest;

    final (:main, :native) = _pickDefault(
      sources,
      targetLang: targetLang,
      nativeLang: nativeLang,
    );

    emit(
      SubtitlesState(
        sources: sources,
        offset: offset,
        nativeSource: native,
        showNative: state.showNative,
        blur: state.blur,
      ),
    );
    final mainLoad = main == null ? null : selectSource(main, mediaId: mediaId);
    // The second line waits for the first: both are read from the same file, and
    // the main line is the one the learner is reading. It is not awaited here.
    if (native != null) {
      unawaited(
        _after(mainLoad, () => selectNative(native, mediaId: mediaId)),
      );
    }
    return await mainLoad;
  }

  /// Runs [next] once [first] is over, however it ended: the second line has its
  /// own failures to report and none of them are the main line's.
  static Future<void> _after(
    Future<void>? first,
    Future<void> Function() next,
  ) async {
    if (first != null) await first.catchError((Object _) {});
    await next();
  }

  /// The main line becomes [source], or none at all when it is null. A source
  /// that is not in the menu yet joins it, which is how a picked file and a
  /// finished transcription both reach the tracks menu.
  ///
  /// A track inside the film is read a stretch at a time: its lines are put on
  /// screen as they arrive, and once they reach [at] the status says loaded —
  /// the film can be watched — while the read runs on to the end. This answers
  /// when the whole track has been read, so a deck is only ever built on a
  /// complete track. Null comes back when there is nothing to load or the reply
  /// was stale.
  ///
  /// [at] is where playback is. The line of the track being replaced stays until
  /// the new one has been read past that point, so switching a track in the
  /// middle of a film never leaves the screen without subtitles.
  Future<LoadedCues?> selectSource(
    SubtitleSource? source, {
    String? mediaId,
    Duration at = Duration.zero,
  }) async {
    final sources = state.sources.contains(source) || source == null
        ? state.sources
        : [...state.sources, source];
    emit(
      state.copyWith(
        sources: sources,
        source: source,
        // The line already on screen stays while another track is read: a blank
        // line is worse than the track before it, and the status says why.
        cues: source == null ? const [] : state.cues,
        status: source == null ? null : const SubtitleLoading(),
      ),
    );
    if (source == null || mediaId == null) return null;

    final request = ++_mainRequest;
    final cues = <Cue>[];
    while (true) {
      final result = await _subtitles.loadCues(
        mediaId: mediaId,
        source: source,
        since: cues.length,
      );
      // Stale if a newer source was chosen, or if the file was closed and
      // another opened while this was in flight.
      if (isClosed || request != _mainRequest || state.source != source) {
        return null;
      }
      switch (result) {
        case Left(value: final failure):
          emit(state.copyWith(status: SubtitleLoadFailed(failure.message)));
          return null;
        case Right(value: final loaded):
          cues.addAll(loaded.cues);
          if (loaded.ready) {
            final lines = List<Cue>.unmodifiable(cues);
            emit(
              state.copyWith(
                sourceId: loaded.sourceId,
                cues: lines,
                status: lines.isEmpty
                    ? const SubtitleEmpty()
                    : SubtitleLinesLoaded(lines.length),
              ),
            );
            return LoadedCues(sourceId: loaded.sourceId, cues: lines);
          }
          final read = List<Cue>.unmodifiable(cues);
          // Lines that have reached the playhead are what watching needs, so the
          // status stops saying the track is still being read; the read itself
          // runs on for the deck, which is built on the complete track.
          final reached = _readPast(read, at);
          emit(
            state.copyWith(
              cues: reached ? read : state.cues,
              status: reached
                  ? SubtitleLinesLoaded(read.length)
                  : SubtitlePreparing(loaded.progress),
            ),
          );
      }
      await Future<void>.delayed(pollEvery);
    }
  }

  /// Whether the lines read so far reach [at]: the last of them starts at or
  /// after it, so the line being watched is among them.
  static bool _readPast(List<Cue> cues, Duration at) =>
      cues.isNotEmpty && cues.last.start >= at;

  /// The second line becomes [source], or none at all when it is null. It never
  /// touches the status line: a second line that will not load is silent.
  Future<void> selectNative(
    SubtitleSource? source, {
    String? mediaId,
    Duration at = Duration.zero,
  }) async {
    emit(
      state.copyWith(
        nativeSource: source,
        nativeCues: source == null ? const [] : state.nativeCues,
      ),
    );
    if (source == null || mediaId == null) return;

    final request = ++_nativeRequest;
    final cues = <Cue>[];
    while (true) {
      final result = await _subtitles.loadCues(
        mediaId: mediaId,
        source: source,
        since: cues.length,
      );
      if (isClosed || request != _nativeRequest || state.nativeSource != source) {
        return;
      }
      switch (result) {
        case Left(value: final failure):
          debugPrint('native subtitles failed: ${failure.message}');
          return;
        case Right(value: final loaded):
          cues.addAll(loaded.cues);
          final read = List<Cue>.unmodifiable(cues);
          emit(
            state.copyWith(
              nativeCues: loaded.ready || _readPast(read, at)
                  ? read
                  : state.nativeCues,
            ),
          );
          if (loaded.ready) return;
      }
      await Future<void>.delayed(pollEvery);
    }
  }

  /// Asks the OS for a subtitle file and loads it as the main line. A cancelled
  /// dialog changes nothing at all.
  Future<LoadedCues?> loadExternalSubtitleFile(
    SubtitleFileTypeLabels labels, {
    String? mediaId,
    Duration at = Duration.zero,
  }) async {
    final picked = await _picker.pick(labels);
    if (isClosed || picked == null) return null;
    return selectSource(picked, mediaId: mediaId, at: at);
  }

  /// Moves the cues by [milliseconds] — the delta, not the new total — and saves
  /// the new total, so the shift is still there next time the file is opened.
  Future<void> shiftOffset(int milliseconds, {String? mediaId}) async {
    final offset = state.offset + Duration(milliseconds: milliseconds);
    emit(state.copyWith(offset: offset, status: SubtitleShifted(offset)));
    if (mediaId == null) return;

    final result = await _subtitles.saveOffset(
      mediaId: mediaId,
      offset: offset,
    );
    if (result case Left(value: final failure)) {
      debugPrint('save offset failed: ${failure.message}');
    }
  }

  void toggleNativeLine() =>
      emit(state.copyWith(showNative: !state.showNative));

  void toggleBlur() => emit(state.copyWith(blur: !state.blur));

  /// Speech recognition is running, and [label] is its progress line.
  void speechRunning(String label) =>
      emit(state.copyWith(status: SubtitleSpeechRunning(label)));

  /// Speech recognition stopped, and [reason] is why.
  void speechFailed(String reason) =>
      emit(state.copyWith(status: SubtitleSpeechFailed(reason)));
}
