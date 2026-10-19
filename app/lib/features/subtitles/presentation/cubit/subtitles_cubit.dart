import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/result.dart';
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
    // Both lines load at once and independently, so the second is not awaited.
    final mainLoad = main == null ? null : selectSource(main, mediaId: mediaId);
    if (native != null) unawaited(selectNative(native, mediaId: mediaId));
    return await mainLoad;
  }

  /// The main line becomes [source], or none at all when it is null. A source
  /// that is not in the menu yet joins it, which is how a picked file and a
  /// finished transcription both reach the tracks menu.
  ///
  /// Answers the cues it loaded, or null when there are none to load or the
  /// reply was stale.
  Future<LoadedCues?> selectSource(
    SubtitleSource? source, {
    String? mediaId,
  }) async {
    final sources = state.sources.contains(source) || source == null
        ? state.sources
        : [...state.sources, source];
    emit(
      state.copyWith(
        sources: sources,
        source: source,
        cues: const [],
        status: source == null ? null : const SubtitleLoading(),
      ),
    );
    if (source == null || mediaId == null) return null;

    final request = ++_mainRequest;
    final result = await _subtitles.loadCues(mediaId: mediaId, source: source);
    // Stale if a newer source was chosen, or if the file was closed and another
    // opened while this was in flight.
    if (isClosed || request != _mainRequest || state.source != source) {
      return null;
    }
    switch (result) {
      case Left(value: final failure):
        emit(state.copyWith(status: SubtitleLoadFailed(failure.message)));
        return null;
      case Right(value: final loaded):
        emit(
          state.copyWith(
            sourceId: loaded.sourceId,
            cues: loaded.cues,
            status: loaded.cues.isEmpty
                ? const SubtitleEmpty()
                : SubtitleLinesLoaded(loaded.cues.length),
          ),
        );
        return loaded;
    }
  }

  /// The second line becomes [source], or none at all when it is null. It never
  /// touches the status line: a second line that will not load is silent.
  Future<void> selectNative(SubtitleSource? source, {String? mediaId}) async {
    emit(state.copyWith(nativeSource: source, nativeCues: const []));
    if (source == null || mediaId == null) return;

    final request = ++_nativeRequest;
    final result = await _subtitles.loadCues(mediaId: mediaId, source: source);
    if (isClosed || request != _nativeRequest || state.nativeSource != source) {
      return;
    }
    switch (result) {
      case Left(value: final failure):
        debugPrint('native subtitles failed: ${failure.message}');
      case Right(value: final loaded):
        emit(state.copyWith(nativeCues: loaded.cues));
    }
  }

  /// Asks the OS for a subtitle file and loads it as the main line. A cancelled
  /// dialog changes nothing at all.
  Future<LoadedCues?> loadExternalSubtitleFile(
    SubtitleFileTypeLabels labels, {
    String? mediaId,
  }) async {
    final picked = await _picker.pick(labels);
    if (isClosed || picked == null) return null;
    return selectSource(picked, mediaId: mediaId);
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
