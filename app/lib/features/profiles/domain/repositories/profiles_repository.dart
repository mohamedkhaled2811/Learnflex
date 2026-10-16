import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';

/// The learners, and which one is active.
abstract interface class ProfilesRepository {
  /// Every profile and the saved active choice.
  Future<Result<({List<Profile> all, int activeId})>> load();

  Future<Result<Unit>> activate(int id);

  /// Creates and activates a profile; [knownTopN] common words are marked known
  /// first.
  Future<Result<Profile>> create({
    required String name,
    required String targetLang,
    required String nativeLang,
    required String level,
    int knownTopN = 0,
  });

  /// Marks [words] known for the active learner; answers how many were new.
  Future<Result<int>> markKnownWords(List<String> words);
}
