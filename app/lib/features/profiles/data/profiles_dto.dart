import 'package:learnflex/features/profiles/domain/entities/profile.dart';

/// The learners' wire shapes: a profile on its own, the whole list with the
/// active choice, and what marking a pasted list of words known added.
///
/// [ProfileDto] is one entity, so it answers [toDomain]. The other two are
/// answers the app reads field by field, so they are already in domain types by
/// the time [fromJson] returns.
class ProfileDto {
  const ProfileDto({
    required this.id,
    required this.name,
    required this.nativeLang,
    required this.targetLang,
    required this.level,
  });

  factory ProfileDto.fromJson(Map<String, dynamic> json) => ProfileDto(
    id: json['id'] as int,
    name: json['name'] as String,
    nativeLang: json['native_lang'] as String,
    targetLang: json['target_lang'] as String,
    level: json['level'] as String,
  );

  final int id;
  final String name;
  final String nativeLang;
  final String targetLang;

  /// A1 to C2, checked by the sidecar when the profile is written.
  final String level;

  Profile toDomain() => Profile(
    id: id,
    name: name,
    nativeLang: nativeLang,
    targetLang: targetLang,
    level: level,
  );
}

/// `GET /profiles`: every learner, and the one the sidecar is answering for.
class ProfilesSnapshotDto {
  const ProfilesSnapshotDto({required this.profiles, required this.activeId});

  factory ProfilesSnapshotDto.fromJson(Map<String, dynamic> json) =>
      ProfilesSnapshotDto(
        profiles: [
          for (final profile in json['profiles'] as List)
            ProfileDto.fromJson(profile as Map<String, dynamic>).toDomain(),
        ],
        activeId: json['active_id'] as int,
      );

  final List<Profile> profiles;

  /// The profile every other request is made as. It is not in [profiles] when the
  /// sidecar has no learner at all, which is why it is an id and not an index.
  final int activeId;

  /// The active learner, or null before one has been made.
  Profile? get active {
    for (final profile in profiles) {
      if (profile.id == activeId) return profile;
    }
    return null;
  }
}

/// `POST /profiles/active/known-words`: how many of the pasted words were new.
///
/// It is a count of what changed rather than of what was sent: a list of the two
/// hundred commonest English words for someone who already knows them adds
/// nothing, and the dialog says so.
class KnownWordsAddedDto {
  const KnownWordsAddedDto({required this.added});

  factory KnownWordsAddedDto.fromJson(Map<String, dynamic> json) =>
      KnownWordsAddedDto(added: json['added'] as int);

  final int added;
}
