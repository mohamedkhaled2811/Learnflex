import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/profiles/data/profiles_dto.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';

const wire = {
  'id': 3,
  'name': 'Mona',
  'native_lang': 'ar',
  'target_lang': 'en',
  'level': 'B2',
};

void main() {
  group('a learner', () {
    test('is read from the sidecar\'s own names for its languages', () {
      expect(
        ProfileDto.fromJson(wire).toDomain(),
        const Profile(
          id: 3,
          name: 'Mona',
          nativeLang: 'ar',
          targetLang: 'en',
          level: 'B2',
        ),
      );
    });
  });

  group('the learners and the active one', () {
    test('come back as a list and an id', () {
      final snapshot = ProfilesSnapshotDto.fromJson({
        'profiles': [
          wire,
          {
            'id': 4,
            'name': 'Sami',
            'native_lang': 'ar',
            'target_lang': 'fr',
            'level': 'A2',
          },
        ],
        'active_id': 4,
      });

      expect(snapshot.profiles, hasLength(2));
      expect(snapshot.profiles.first.name, 'Mona');
      expect(snapshot.activeId, 4);
      expect(snapshot.active?.name, 'Sami');
    });

    test(
      'with no learner yet there is an active id and nothing to go with it',
      () {
        // Before a profile is made the sidecar still answers with an id it picked;
        // nothing above the data layer has to know that there is no profile to find.
        final snapshot = ProfilesSnapshotDto.fromJson(const {
          'profiles': <dynamic>[],
          'active_id': 1,
        });

        expect(snapshot.profiles, isEmpty);
        expect(snapshot.active, isNull);
      },
    );
  });

  test('marking a pasted list known answers how many were new', () {
    expect(KnownWordsAddedDto.fromJson(const {'added': 42}).added, 42);
    expect(
      KnownWordsAddedDto.fromJson(const {'added': 0}).added,
      0,
      reason: 'every word was already known, which is worth saying out loud',
    );
  });
}
