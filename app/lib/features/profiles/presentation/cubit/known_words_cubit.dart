import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/features/profiles/domain/repositories/profiles_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/known_words_state.dart';

class KnownWordsCubit extends AppCubit<KnownWordsState> {
  KnownWordsCubit(this._profiles) : super(const KnownWordsState());

  final ProfilesRepository _profiles;

  /// Marks [words] known for the active learner; returns how many were new, or
  /// null when it failed, with [KnownWordsState.error] saying why.
  Future<int?> mark(List<String> words) async {
    emit(const KnownWordsState(busy: true));
    final result = await _profiles.markKnownWords(words);
    if (isClosed) return result.fold((_) => null, (added) => added);
    return result.fold(
      (failure) {
        emit(KnownWordsState(error: failure.message));
        return null;
      },
      (added) {
        emit(const KnownWordsState());
        return added;
      },
    );
  }
}
