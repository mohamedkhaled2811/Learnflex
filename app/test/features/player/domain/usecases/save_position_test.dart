import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/player/domain/repositories/media_repository.dart';
import 'package:learnflex/features/player/domain/usecases/save_position.dart';
import 'package:mocktail/mocktail.dart';

class FakeMedia extends Mock implements MediaRepository {}

void main() {
  const hour = Duration(hours: 1);

  group('what a save stores', () {
    test('the position, while the film has a way to run', () {
      final to = positionToSave(
        duration: hour,
        position: const Duration(minutes: 30),
        resumeOffered: false,
      );

      expect(to?.position, const Duration(minutes: 30));
      expect(to?.finished, isFalse);
    });

    test('the start, within ten seconds of the end', () {
      final to = positionToSave(
        duration: hour,
        position: hour - const Duration(seconds: 5),
        resumeOffered: false,
      );

      expect(to?.position, Duration.zero);
      expect(to?.finished, isTrue);
    });

    test('nothing, while the resume offer is unanswered', () {
      expect(
        positionToSave(
          duration: hour,
          position: const Duration(minutes: 30),
          resumeOffered: true,
        ),
        isNull,
      );
    });

    test('nothing, before the engine has read the length', () {
      expect(
        positionToSave(
          duration: Duration.zero,
          position: const Duration(minutes: 30),
          resumeOffered: false,
        ),
        isNull,
      );
    });
  });

  group('the save itself', () {
    late FakeMedia media;

    setUpAll(() {
      registerFallbackValue(Duration.zero);
      registerFallbackValue('');
      registerFallbackValue(false);
    });

    setUp(() {
      media = FakeMedia();
      when(
        () => media.savePosition(
          any(),
          position: any(named: 'position'),
          finished: any(named: 'finished'),
        ),
      ).thenAnswer((_) async => const Right(unit));
    });

    test('is made under the file the sidecar knows it by', () async {
      final saved = await SavePosition(media)(
        mediaId: 'm1',
        duration: hour,
        position: const Duration(minutes: 30),
        resumeOffered: false,
      );

      expect(saved, isA<Right<Failure, Unit>>());
      verify(
        () => media.savePosition(
          'm1',
          position: const Duration(minutes: 30),
          finished: false,
        ),
      ).called(1);
    });

    test('is not made at all before a file is registered', () async {
      final saved = await SavePosition(media)(
        mediaId: null,
        duration: hour,
        position: const Duration(minutes: 30),
        resumeOffered: false,
      );

      expect(saved, isNull);
      verifyNever(
        () => media.savePosition(
          any(),
          position: any(named: 'position'),
          finished: any(named: 'finished'),
        ),
      );
    });
  });
}
