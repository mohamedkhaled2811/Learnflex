import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/library/domain/repositories/library_repository.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';

/// The library: every video the added folders hold, adding another folder,
/// browsing its folders and narrowing the grid.
class LibraryCubit extends AppCubit<LibraryState> {
  LibraryCubit(this._library, this._addFolder) : super(const LibraryState());

  final LibraryRepository _library;
  final AddMediaFolder _addFolder;

  /// The number of the newest library request; answers to older ones are
  /// dropped.
  int _request = 0;

  /// How long a library the sidecar is still measuring waits before it is
  /// read again; a read that still answers probing asks again.
  static const _probingRetryDelay = Duration(seconds: 1);

  Timer? _probingRetry;

  /// The first load: the library and the provider.
  Future<void> load() => Future.wait([refresh(), loadProvider()]);

  /// Reads the folders again, for the files added since the last read; a folder
  /// added or dropped in the settings is seen here too.
  Future<void> refresh() async {
    final request = ++_request;
    emit(state.copyWith(loading: true, error: null));
    final result = await _library.library();
    if (isClosed || request != _request) return;
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (library) {
        emit(state.copyWith(library: library, loading: false));
        _probingRetry?.cancel();
        if (library.probing) {
          _probingRetry = Timer(_probingRetryDelay, () {
            if (!isClosed && request == _request) refresh();
          });
        }
      },
    );
  }

  /// Adds [path] to the folders the library reads, then shows what it holds. A
  /// failure is reported and the library stays as it was.
  Future<void> addFolder(String path) async {
    final request = ++_request;
    emit(state.copyWith(loading: true, error: null));
    final added = await _addFolder(path);
    if (isClosed || request != _request) return;
    if (added case Left(value: final failure)) {
      emit(state.copyWith(loading: false, error: failure.message));
      return;
    }
    await refresh();
  }

  /// Loads the provider's preset and whether it is remote; the library shows
  /// without either, so a failure is logged and left out.
  Future<void> loadProvider() async {
    final result = await _library.provider();
    result.fold((failure) => debugPrint('library provider: $failure'), (
      provider,
    ) {
      if (!isClosed) emit(state.copyWith(provider: provider));
    });
  }

  void filterBy(LibraryFilter filter) => emit(state.copyWith(filter: filter));

  void search(String query) => emit(state.copyWith(query: query));

  /// Browses [folder], one of the entries of the folder browsed now.
  void open(VideoFolder folder) =>
      emit(state.copyWith(trail: [..._shown, folder.path]));

  /// Goes back up to the folder [depth] levels below the root; zero is the
  /// root.
  void closeTo(int depth) =>
      emit(state.copyWith(trail: _shown.take(depth).toList()));

  @override
  Future<void> close() {
    _probingRetry?.cancel();
    return super.close();
  }

  /// The trail down to the folder the grid shows; a folder a refresh took
  /// away, and the ones under it, are dropped.
  List<String> get _shown => [for (final f in state.opened) f.path];
}
