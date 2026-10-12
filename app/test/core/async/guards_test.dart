import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/async/guards.dart';

void main() {
  group('InFlight', () {
    test('a second call while the first is pending joins it instead of loading again', () async {
      final inFlight = InFlight<String, int>();
      final completer = Completer<int>();
      var loads = 0;

      final first = inFlight.run('k', () {
        loads++;
        return completer.future;
      });
      final second = inFlight.run('k', () {
        loads++;
        return Future.value(2);
      });

      expect(loads, 1);
      expect(identical(first, second), isTrue);

      completer.complete(1);
      expect(await first, 1);
      expect(await second, 1);
      expect(inFlight.length, 0);
    });

    test('different keys load independently', () async {
      final inFlight = InFlight<String, int>();
      var loads = 0;

      expect(await inFlight.run('a', () async => loads++), 0);
      expect(await inFlight.run('b', () async => loads++), 1);
      expect(loads, 2);
    });

    test('a failed load is not reused and its key is freed', () async {
      final inFlight = InFlight<String, int>();
      var attempts = 0;

      Future<int> attempt() async {
        attempts++;
        if (attempts == 1) throw StateError('first try fails');
        return 7;
      }

      await expectLater(inFlight.run('k', attempt), throwsStateError);
      expect(inFlight.length, 0);
      expect(await inFlight.run('k', attempt), 7);
      expect(attempts, 2);
    });
  });
}
