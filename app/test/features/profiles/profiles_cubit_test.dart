import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';
import 'package:learnflex/features/profiles/domain/repositories/profiles_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:mocktail/mocktail.dart';

class FakeProfiles extends Mock implements ProfilesRepository {}

Profile profile(int id, String name) => Profile(
  id: id,
  name: name,
  nativeLang: 'ar',
  targetLang: 'en',
  level: 'B1',
);

void main() {
  late FakeProfiles profiles;
  late ProfilesCubit cubit;

  setUp(() {
    profiles = FakeProfiles();
    cubit = ProfilesCubit(profiles);
  });

  tearDown(() => cubit.close());

  test('load brings the profiles and the saved choice', () async {
    when(() => profiles.load()).thenAnswer(
      (_) async =>
          Right((all: [profile(1, 'Me'), profile(2, 'Sara')], activeId: 2)),
    );

    await cubit.load();

    expect(cubit.state.loading, isFalse);
    expect(cubit.state.error, isNull);
    expect(cubit.state.all.length, 2);
    expect(cubit.state.active.name, 'Sara');
  });

  test('a load that fails says why and stops loading', () async {
    when(() => profiles.load()).thenAnswer(
      (_) async => const Left(NetworkFailure(message: 'connection refused')),
    );

    await cubit.load();

    expect(cubit.state.loading, isFalse);
    expect(cubit.state.error, 'connection refused');
  });

  test('activate switches learner once the sidecar has agreed', () async {
    when(() => profiles.load()).thenAnswer(
      (_) async =>
          Right((all: [profile(1, 'Me'), profile(2, 'Sara')], activeId: 1)),
    );
    when(() => profiles.activate(any())).thenAnswer((_) async => Right(unit));
    await cubit.load();

    expect(await cubit.activate(2), isTrue);
    expect(cubit.state.activeId, 2);
    expect(cubit.state.busy, isFalse);
    expect(cubit.state.error, isNull);
  });

  test('a refused activate keeps the learner that was active', () async {
    when(() => profiles.load()).thenAnswer(
      (_) async =>
          Right((all: [profile(1, 'Me'), profile(2, 'Sara')], activeId: 1)),
    );
    when(() => profiles.activate(any())).thenAnswer(
      (_) async =>
          const Left(ServerFailure(status: 500, message: 'could not switch')),
    );
    await cubit.load();

    expect(await cubit.activate(2), isFalse);
    expect(cubit.state.activeId, 1);
    expect(cubit.state.error, 'could not switch');
  });

  test('create appends the new profile and makes it the active one', () async {
    when(() => profiles.load())
        .thenAnswer((_) async => Right((all: [profile(1, 'Me')], activeId: 1)));
    when(
      () => profiles.create(
        name: any(named: 'name'),
        targetLang: any(named: 'targetLang'),
        nativeLang: any(named: 'nativeLang'),
        level: any(named: 'level'),
        knownTopN: any(named: 'knownTopN'),
      ),
    ).thenAnswer((_) async => Right(profile(3, 'Youssef')));
    await cubit.load();

    final created = await cubit.create(
      name: 'Youssef',
      targetLang: 'en',
      nativeLang: 'ar',
      level: 'C1',
      knownTopN: 8000,
    );

    expect(created?.id, 3);
    expect(cubit.state.all.length, 2);
    expect(cubit.state.activeId, 3);
    verify(
      () => profiles.create(
        name: 'Youssef',
        targetLang: 'en',
        nativeLang: 'ar',
        level: 'C1',
        knownTopN: 8000,
      ),
    ).called(1);
  });
}
