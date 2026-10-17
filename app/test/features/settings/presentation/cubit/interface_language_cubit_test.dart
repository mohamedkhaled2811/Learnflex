import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:mocktail/mocktail.dart';

class FakeLanguages extends Mock implements InterfaceLanguageRepository {}

void main() {
  late FakeLanguages languages;
  late InterfaceLanguageCubit cubit;

  setUp(() {
    languages = FakeLanguages();
    cubit = InterfaceLanguageCubit(languages);
  });

  tearDown(() => cubit.close());

  test('load brings the saved language to the state', () async {
    when(() => languages.load()).thenAnswer((_) async => const Right('ar'));

    await cubit.load();

    expect(cubit.state.language, 'ar');
    expect(cubit.state.error, isNull);
  });

  test('a sidecar that will not answer leaves the fallback standing', () async {
    when(() => languages.load()).thenAnswer(
      (_) async => const Left(NetworkFailure(message: 'down')),
    );

    await cubit.load();

    expect(cubit.state.language, 'en');
  });

  test('switchTo switches at once and remembers the choice', () async {
    when(() => languages.save(any())).thenAnswer((_) async => Right(unit));

    await cubit.switchTo('ar');

    expect(cubit.state.language, 'ar');
    verify(() => languages.save('ar')).called(1);
  });

  test('a save that fails leaves the switch standing and says why', () async {
    when(() => languages.save(any())).thenAnswer(
      (_) async => const Left(ServerFailure(status: 500, message: 'no')),
    );

    await cubit.switchTo('ar');

    expect(cubit.state.language, 'ar');
    expect(cubit.state.error, 'no');
  });

  test('a language the app does not write is ignored', () async {
    await cubit.switchTo('klingon');

    expect(cubit.state.language, 'en');
    verifyNever(() => languages.save(any()));
  });
}
