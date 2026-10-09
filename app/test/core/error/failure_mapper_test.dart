import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/sidecar.dart' show SidecarError;

void main() {
  group('toFailure', () {
    test(
      'maps a non-200 from the sidecar to ServerFailure and keeps the status',
      () {
        final failure = toFailure(SidecarError(503, 'boom'));

        expect(failure, isA<ServerFailure>());
        expect((failure as ServerFailure).status, 503);
        expect(failure.message, 'boom');
      },
    );

    test('maps a 404 to ServerFailure with its status', () {
      final failure = toFailure(SidecarError(404, 'not found'));

      expect(failure, isA<ServerFailure>());
      expect((failure as ServerFailure).status, 404);
    });

    test('maps a refused socket to NetworkFailure', () {
      final failure = toFailure(const SocketException('connection refused'));

      expect(failure, isA<NetworkFailure>());
      expect(failure.message, 'connection refused');
    });

    test('maps a timeout with no message to NetworkFailure', () {
      expect(toFailure(TimeoutException(null)), isA<NetworkFailure>());
    });

    test('maps bad JSON to ValidationFailure', () {
      final failure = toFailure(const FormatException('bad json'));

      expect(failure, isA<ValidationFailure>());
      expect(failure.message, 'bad json');
    });

    test('maps a dead sidecar at startup to StartupFailure', () {
      final failure = toFailure(StateError('Sidecar exited during startup'));

      expect(failure, isA<StartupFailure>());
      expect(failure.message, 'Sidecar exited during startup');
    });

    test('maps a missing interpreter to StartupFailure', () {
      expect(toFailure(ProcessException('python', [])), isA<StartupFailure>());
    });

    test('maps an unmapped error to NetworkFailure, never throws', () {
      final failure = toFailure(ArgumentError('x'));

      expect(failure, isA<NetworkFailure>());
      expect(failure.message, contains('Invalid argument'));
    });

    test('passes an existing Failure through untouched', () {
      final original = const ServerFailure(status: 418, message: 'teapot');

      expect(toFailure(original), same(original));
    });

    test('ServerFailures with different statuses are not equal', () {
      expect(
        const ServerFailure(status: 404, message: 'not found'),
        isNot(const ServerFailure(status: 500, message: 'not found')),
      );
    });
  });

  test('Failure.toString names the type and the message', () {
    expect(
      const NetworkFailure(message: 'connection refused').toString(),
      'NetworkFailure: connection refused',
    );
  });
}
