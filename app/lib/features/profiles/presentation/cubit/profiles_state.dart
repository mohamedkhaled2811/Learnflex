import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';

/// The learners and which one is active.
class ProfilesState extends Equatable {
  const ProfilesState({
    this.all = const [],
    this.activeId,
    this.loading = true,
    this.busy = false,
    this.error,
  });

  final List<Profile> all;
  final int? activeId;

  /// The first load has not answered yet.
  final bool loading;

  /// An activate or a create is in flight.
  final bool busy;

  /// Why the last load, activate or create failed. Cleared when the next one starts.
  final String? error;

  /// The active learner. Throws a `StateError` when no profile has [activeId].
  Profile get active => all.firstWhere((p) => p.id == activeId);

  /// The active learner, or null when no profile has [activeId].
  Profile? get activeOrNull {
    for (final p in all) {
      if (p.id == activeId) return p;
    }
    return null;
  }

  ProfilesState copyWith({
    List<Profile>? all,
    int? activeId,
    bool? loading,
    bool? busy,
    Object? error = unset,
  }) => ProfilesState(
    all: all ?? this.all,
    activeId: activeId ?? this.activeId,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: identical(error, unset) ? this.error : error as String?,
  );

  @override
  List<Object?> get props => [all, activeId, loading, busy, error];
}
