import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';
import 'package:learnflex/features/profiles/domain/repositories/profiles_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_state.dart';

/// Who is watching: the profiles, the active choice, and switching or creating
/// a learner.
class ProfilesCubit extends Cubit<ProfilesState> {
  ProfilesCubit(this._profiles) : super(const ProfilesState());

  final ProfilesRepository _profiles;

  /// Loads the profiles and the saved active choice.
  Future<void> load() async {
    emit(state.copyWith(loading: true, error: null));
    try {
      final loaded = await _profiles.load();
      if (isClosed) return;
      emit(
        ProfilesState(
          all: loaded.all,
          activeId: loaded.activeId,
          loading: false,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: messageFor(error)));
    }
  }

  /// Makes [id] the active learner. False when it failed; [ProfilesState.error]
  /// then says why.
  Future<bool> activate(int id) async {
    if (state.busy) return false;
    emit(state.copyWith(busy: true, error: null));
    try {
      await _profiles.activate(id);
      if (isClosed) return true;
      emit(state.copyWith(activeId: id, busy: false));
      return true;
    } catch (error) {
      if (isClosed) return false;
      emit(state.copyWith(busy: false, error: messageFor(error)));
      return false;
    }
  }

  /// Creates and activates a profile. Null when it failed; [ProfilesState.error]
  /// then says why.
  Future<Profile?> create({
    required String name,
    required String targetLang,
    required String nativeLang,
    required String level,
    int knownTopN = 0,
  }) async {
    if (state.busy) return null;
    emit(state.copyWith(busy: true, error: null));
    try {
      final profile = await _profiles.create(
        name: name,
        targetLang: targetLang,
        nativeLang: nativeLang,
        level: level,
        knownTopN: knownTopN,
      );
      if (isClosed) return profile;
      emit(
        state.copyWith(
          all: [...state.all, profile],
          activeId: profile.id,
          busy: false,
        ),
      );
      return profile;
    } catch (error) {
      if (isClosed) return null;
      emit(state.copyWith(busy: false, error: messageFor(error)));
      return null;
    }
  }
}
