import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/features/library/domain/repositories/library_repository.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';

/// The library: which folder it shows, going to another, and narrowing the
/// grid.
class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit(this._library) : super(const LibraryState());

  final LibraryRepository _library;

  /// The number of the newest folder request; answers to older ones are dropped.
  int _request = 0;

  /// The first load: the folder shown last and the provider.
  Future<void> load() => Future.wait([open(), loadProvider()]);

  /// Shows the folder at [path], or without one the folder shown last. Going to
  /// another folder resets the filter and the search.
  Future<void> open([String? path]) async {
    final request = ++_request;
    final moving = path != null && path != state.folder?.path;
    emit(
      state.copyWith(
        loading: true,
        error: null,
        filter: moving ? LibraryFilter.all : null,
        query: moving ? '' : null,
      ),
    );
    final result = await _library.folder(path);
    if (isClosed || request != _request) return;
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (folder) => emit(state.copyWith(folder: folder, loading: false)),
    );
  }

  /// Loads the folder shown again, for the progress made in the player.
  Future<void> refresh() => open(state.folder?.path);

  /// Loads the provider's preset and whether it is remote; the folder shows
  /// without either, so a failure is logged and left out.
  Future<void> loadProvider() async {
    final result = await _library.provider();
    result.fold(
      (failure) => debugPrint('library provider: $failure'),
      (provider) {
        if (!isClosed) emit(state.copyWith(provider: provider));
      },
    );
  }

  void filterBy(LibraryFilter filter) => emit(state.copyWith(filter: filter));

  void search(String query) => emit(state.copyWith(query: query));
}
