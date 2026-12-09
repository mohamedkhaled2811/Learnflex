import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:learnflex/features/settings/domain/usecases/load_media_folders.dart';
import 'package:learnflex/features/settings/domain/usecases/remove_media_folder.dart';
import 'package:learnflex/features/settings/presentation/cubit/media_folders_state.dart';

/// The folders the library reads videos from: reading them, adding one, and
/// dropping one. Each add and remove answers the folders that are read
/// afterwards, so the list on screen is the sidecar's own.
class MediaFoldersCubit extends AppCubit<MediaFoldersState> {
  MediaFoldersCubit(this._load, this._add, this._remove)
    : super(const MediaFoldersState());

  final LoadMediaFolders _load;
  final AddMediaFolder _add;
  final RemoveMediaFolder _remove;

  Future<void> open() async {
    emit(state.copyWith(loading: true));
    _answer(await _load(), loading: false);
  }

  Future<void> add(String path) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    _answer(await _add(path), busy: false);
  }

  Future<void> remove(String path) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    _answer(await _remove(path), busy: false);
  }

  /// Writes what a call answered: the folders it read, or why it failed.
  void _answer(Result<List<MediaFolder>> result, {bool? loading, bool? busy}) {
    if (isClosed) return;
    switch (result) {
      case Right(value: final folders):
        emit(
          state.copyWith(
            folders: folders,
            loading: loading,
            busy: busy,
            error: null,
          ),
        );
      case Left(value: final failure):
        emit(
          state.copyWith(loading: loading, busy: busy, error: failure.message),
        );
    }
  }
}
