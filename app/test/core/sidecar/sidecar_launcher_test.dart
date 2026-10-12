import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/error/sidecar_startup_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_launcher.dart';

void main() {
  test(
    'startup health polling shares one budget across attempts and delays',
    () async {
      final processExitCode = Completer<int>();
      var attempts = 0;
      final elapsed = Stopwatch()..start();

      await expectLater(
        waitForSidecarHealth(
          checkHealth: (remaining) async {
            attempts++;
            if (attempts == 1) return false;
            await Future<void>.delayed(remaining);
            throw TimeoutException('health check consumed remaining budget');
          },
          processExitCode: processExitCode.future,
          startupTimeout: const Duration(milliseconds: 120),
          retryInterval: const Duration(milliseconds: 40),
        ),
        throwsA(isA<SidecarStartupException>()),
      );

      elapsed.stop();
      expect(attempts, 2);
      expect(elapsed.elapsed, lessThan(const Duration(milliseconds: 300)));
      processExitCode.complete(0);
    },
  );
}
