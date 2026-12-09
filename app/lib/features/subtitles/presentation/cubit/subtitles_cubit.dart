import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/loaded_cues.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';
import 'package:learnflex/features/subtitles/domain/repositories/subtitle_repository.dart';
import 'package:learnflex/features/subtitles/domain/usecases/pick_default_source.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';

/// Coordinates subtitle sources and display state for the open media file.
class SubtitlesCubit extends AppCubit<SubtitlesState> {
  SubtitlesCubit(this._subtitles, this._picker, this._pickDefault)
    : super(const SubtitlesState());

  final SubtitleRepository _subtitles;
  final SubtitleFilePicker _picker;
  final PickDefaultSource _pickDefault;

  /// Request generations invalidate stale main and native subtitle updates.
  int _mainRequest = 0;
  int _nativeRequest = 0;

  /// Resets subtitle data for the next media file.
  void clear() {
    ++_mainRequest;
    ++_nativeRequest;
    emit(SubtitlesState(showNative: state.showNative, blur: state.blur));
  }

  /// Loads the selected sources and returns the main source's completed cues.
  Future<LoadedCues?> sourcesLoaded(
    List<SubtitleSource> sources, {
    required Duration offset,
    required String targetLang,
    required String nativeLang,
    String? audioLanguage,
    String? mediaId,
  }) async {
    ++_mainRequest;
    ++_nativeRequest;

    final (:main, :native) = _pickDefault(
      sources,
      targetLang: targetLang,
      nativeLang: nativeLang,
      audioLanguage: audioLanguage,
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
    // Load the native source after the main source.
    if (native != null) {
      unawaited(_after(mainLoad, () => selectNative(native, mediaId: mediaId)));
    }
    return await mainLoad;
  }

  /// Runs [next] after [first] completes.
  static Future<void> _after(
    Future<void>? first,
    Future<void> Function() next,
  ) async {
    if (first != null) await first.catchError((Object _) {});
    await next();
  }

  /// Selects [source], retaining the current cues until the new source covers
  /// [at]. Returns all cues after the source has finished loading.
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
        cues: source == null ? const [] : state.cues,
        status: source == null ? null : const SubtitleLoading(),
      ),
    );
    if (source == null || mediaId == null) return null;

    final request = ++_mainRequest;
    final cues = <Cue>[];
    int? sourceId;
    await for (final result in _subtitles.watchCues(
      mediaId: mediaId,
      source: source,
    )) {
      if (isClosed || request != _mainRequest || state.source != source) {
        return null;
      }
      switch (result) {
        case Left(value: final failure):
          emit(state.copyWith(status: SubtitleLoadFailed(failure.message)));
          return null;
        case Right(value: final update):
          cues.addAll(update.cues);
          sourceId = update.sourceId ?? sourceId;
          final read = List<Cue>.unmodifiable(cues);
          if (update.isComplete) {
            emit(
              state.copyWith(
                sourceId: sourceId,
                cues: read,
                status: read.isEmpty
                    ? const SubtitleEmpty()
                    : SubtitleLinesLoaded(read.length),
              ),
            );
            return LoadedCues(sourceId: sourceId, cues: read);
          }
          final reached = _readPast(update.readThrough, at);
          emit(
            state.copyWith(
              cues: reached ? read : state.cues,
              status: reached
                  ? SubtitleLinesLoaded(read.length)
                  : SubtitlePreparing(update.progress),
            ),
          );
      }
    }
    return null;
  }

  static bool _readPast(Duration? readThrough, Duration at) =>
      readThrough != null && readThrough >= at;

  /// Selects the native subtitle source without changing the main status.
  Future<void> selectNative(
    SubtitleSource? source, {
    String? mediaId,
    Duration at = Duration.zero,
  }) async {
    // A load that finishes after the screen is gone has no one to tell.
    if (isClosed) return;
    emit(
      state.copyWith(
        nativeSource: source,
        nativeCues: source == null ? const [] : state.nativeCues,
      ),
    );
    if (source == null || mediaId == null) return;

    final request = ++_nativeRequest;
    final cues = <Cue>[];
    await for (final result in _subtitles.watchCues(
      mediaId: mediaId,
      source: source,
    )) {
      if (isClosed ||
          request != _nativeRequest ||
          state.nativeSource != source) {
        return;
      }
      switch (result) {
        case Left(value: final failure):
          debugPrint('native subtitles failed: ${failure.message}');
          return;
        case Right(value: final update):
          cues.addAll(update.cues);
          final read = List<Cue>.unmodifiable(cues);
          emit(
            state.copyWith(
              nativeCues: update.isComplete || _readPast(update.readThrough, at)
                  ? read
                  : state.nativeCues,
            ),
          );
          if (update.isComplete) return;
      }
    }
  }

  /// Picks a subtitle file and selects it as the main source.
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
