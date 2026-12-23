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
    ({Duration position, bool finished})? watching(
      Duration position, {
      Duration duration = hour,
      bool watchingStarted = true,
    }) => positionToSave(
      duration: duration,
      position: position,
      reason: SaveReason.watching,
      watchingStarted: watchingStarted,
    );

    test('the position, while the film has a way to run', () {
      final to = watching(const Duration(minutes: 30));

      expect(to?.position, const Duration(minutes: 30));
      expect(to?.finished, isFalse);
    });

    test('the start, within ten seconds of the end', () {
      final to = watching(hour - const Duration(seconds: 5));

      expect(to?.position, Duration.zero);
      expect(to?.finished, isTrue);
    });

    test('the position, exactly ten seconds from the end', () {
      final to = watching(hour - const Duration(seconds: 10));

      expect(to?.position, hour - const Duration(seconds: 10));
      expect(to?.finished, isFalse);
    });

    test('the position, just outside the finished window', () {
      final to = watching(hour - const Duration(seconds: 11));

      expect(to?.position, hour - const Duration(seconds: 11));
      expect(to?.finished, isFalse);
    });

    test('nothing, before watching has started', () {
      // Opening a file, or putting its resume offer away, must not overwrite
      // the offered spot with the start the engine opened at.
      expect(
        watching(const Duration(minutes: 30), watchingStarted: false),
        isNull,
      );
    });

    test('nothing, before the engine has read the length', () {
      expect(
        watching(const Duration(minutes: 30), duration: Duration.zero),
        isNull,
      );
    });
  });

  group('the spots an explicit answer stores', () {
    ({Duration position, bool finished})? save(
      SaveReason reason,
      Duration position, {
      Duration duration = hour,
      bool watchingStarted = false,
    }) => positionToSave(
      duration: duration,
      position: position,
      reason: reason,
      watchingStarted: watchingStarted,
    );

    test('resumed stores the offered spot, watched or not yet started', () {
      final to = save(SaveReason.resumed, const Duration(minutes: 20));

      expect(to?.position, const Duration(minutes: 20));
      expect(to?.finished, isFalse);
    });

    test('resumed stores the spot even before the length is read', () {
      final to = save(
        SaveReason.resumed,
        const Duration(minutes: 20),
        duration: Duration.zero,
      );

      expect(to?.position, const Duration(minutes: 20));
      expect(to?.finished, isFalse);
    });

    test('resumed near the end stores the start, finished', () {
      final to = save(SaveReason.resumed, hour - const Duration(seconds: 3));

      expect(to?.position, Duration.zero);
      expect(to?.finished, isTrue);
    });

    test('cleared always stores the start, unfinished', () {
      for (final position in [
        Duration.zero,
        const Duration(minutes: 20),
        hour,
      ]) {
        final to = save(SaveReason.cleared, position, watchingStarted: true);

        expect(to?.position, Duration.zero);
        expect(to?.finished, isFalse);
      }
    });

    test('cleared stores the start before the length is read', () {
      final to = save(
        SaveReason.cleared,
        const Duration(minutes: 20),
        duration: Duration.zero,
      );

      expect(to?.position, Duration.zero);
      expect(to?.finished, isFalse);
    });
  });

  group('the rules hold for every spot', () {
    final durations = [
      Duration.zero,
      const Duration(seconds: 30),
      hour,
      const Duration(hours: 3),
    ];

    test('a watching save stores nothing until watching has started', () {
      for (final duration in durations) {
        for (var minutes = -5; minutes <= 185; minutes += 7) {
          expect(
            positionToSave(
              duration: duration,
              position: Duration(minutes: minutes),
              reason: SaveReason.watching,
              watchingStarted: false,
            ),
            isNull,
          );
        }
      }
    });

    test('a watching save stores nothing without a length', () {
      for (var minutes = -5; minutes <= 185; minutes += 7) {
        expect(
          positionToSave(
            duration: Duration.zero,
            position: Duration(minutes: minutes),
            reason: SaveReason.watching,
            watchingStarted: true,
          ),
          isNull,
        );
      }
    });

    test(
      'a stored watching or resumed spot is never negative or past its end',
      () {
        for (final reason in [SaveReason.watching, SaveReason.resumed]) {
          for (final duration in durations) {
            for (var seconds = -30; seconds <= 3 * 3600; seconds += 997) {
              final to = positionToSave(
                duration: duration,
                position: Duration(seconds: seconds),
                reason: reason,
                watchingStarted: true,
              );
              if (to == null) continue;
              expect(
                to.position.isNegative,
                isFalse,
                reason: '$reason $duration $seconds',
              );
              if (to.finished) {
                expect(to.position, Duration.zero);
              } else if (duration > Duration.zero) {
                expect(
                  to.position,
                  Duration(seconds: seconds < 0 ? 0 : seconds),
                );
                expect(
                  duration - to.position,
                  greaterThanOrEqualTo(const Duration(seconds: 10)),
                );
              }
            }
          }
        }
      },
    );

    test('a cleared save is always the unfinished start', () {
      for (final duration in durations) {
        for (var seconds = -30; seconds <= 3 * 3600; seconds += 1499) {
          expect(
            positionToSave(
              duration: duration,
              position: Duration(seconds: seconds),
              reason: SaveReason.cleared,
              watchingStarted: seconds.isEven,
            ),
            (position: Duration.zero, finished: false),
          );
        }
      }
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
        reason: SaveReason.watching,
        watchingStarted: true,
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
        reason: SaveReason.cleared,
        watchingStarted: true,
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

    test('a watching save before watching started makes no call', () async {
      final saved = await SavePosition(media)(
        mediaId: 'm1',
        duration: hour,
        position: Duration.zero,
        reason: SaveReason.watching,
        watchingStarted: false,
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
