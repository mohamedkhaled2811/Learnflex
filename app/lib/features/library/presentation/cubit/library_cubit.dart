import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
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
    try {
      final folder = await _library.folder(path);
      if (isClosed || request != _request) return;
      emit(state.copyWith(folder: folder, loading: false));
    } catch (error) {
      if (isClosed || request != _request) return;
      emit(state.copyWith(loading: false, error: messageFor(error)));
    }
  }

  /// Loads the folder shown again, for the progress made in the player.
  Future<void> refresh() => open(state.folder?.path);

  Future<void> loadProvider() async {
    try {
      final provider = await _library.provider();
      if (!isClosed) emit(state.copyWith(provider: provider));
    } catch (error) {
      debugPrint('library provider: $error');
    }
  }

  void filterBy(LibraryFilter filter) => emit(state.copyWith(filter: filter));

  void search(String query) => emit(state.copyWith(query: query));
}
