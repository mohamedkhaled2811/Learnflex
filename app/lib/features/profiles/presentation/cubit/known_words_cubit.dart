import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/features/profiles/domain/repositories/profiles_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/known_words_state.dart';

class KnownWordsCubit extends Cubit<KnownWordsState> {
  KnownWordsCubit(this._profiles) : super(const KnownWordsState());

  final ProfilesRepository _profiles;

  /// Marks [words] known for the active learner; returns how many were new, or
  /// null when it failed, with [KnownWordsState.error] saying why.
  Future<int?> mark(List<String> words) async {
    emit(const KnownWordsState(busy: true));
    try {
      final added = await _profiles.markKnownWords(words);
      if (isClosed) return added;
      emit(const KnownWordsState());
      return added;
    } catch (error) {
      if (isClosed) return null;
      emit(KnownWordsState(error: messageFor(error)));
      return null;
    }
  }
}
