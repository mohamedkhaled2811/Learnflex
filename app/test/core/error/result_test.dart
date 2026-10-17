import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';

void main() {
  test('a request that worked answers its value', () async {
    expect(await attempt(() async => 7), const Right<Failure, int>(7));
  });

  test('a known error answers the Failure it maps to', () async {
    final result = await attempt<void>(() async {
      throw const SidecarException(503, 'the sidecar is not ready');
    });

    expect(
      result,
      const Left<Failure, void>(
        ServerFailure(status: 503, message: 'the sidecar is not ready'),
      ),
    );
  });

  test('an error with no classification still answers a Failure', () async {
    final result = await attempt<void>(() async {
      throw StateError('bad state');
    });

    expect(
      result,
      const Left<Failure, void>(
        UnexpectedFailure(message: 'Bad state: bad state'),
      ),
    );
  });

  test(
    'a socket that refused is a NetworkFailure, not an unexpected one',
    () async {
      final result = await attempt<void>(() async {
        throw const SocketException('connection refused');
      });

      expect(result.isLeft(), isTrue);
      expect(
        result.fold((failure) => failure, (_) => null),
        isA<NetworkFailure>().having(
          (f) => f.message,
          'message',
          'connection refused',
        ),
      );
    },
  );
}
