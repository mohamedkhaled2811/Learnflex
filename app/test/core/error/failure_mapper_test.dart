import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/error/sidecar_startup_exception.dart';

void main() {
  group('toFailure', () {
    test('maps a non-200 sidecar response and keeps the status', () {
      final failure = toFailure(const SidecarException(503, 'boom'));

      expect(failure, isA<ServerFailure>());
      expect((failure as ServerFailure).status, 503);
      expect(failure.message, 'boom');
    });

    test('maps a sidecar startup exception to StartupFailure', () {
      final failure = toFailure(const SidecarStartupException('did not start'));

      expect(failure, isA<StartupFailure>());
      expect(failure?.message, 'did not start');
    });

    test('maps a refused socket to NetworkFailure', () {
      final failure = toFailure(const SocketException('connection refused'));

      expect(failure, isA<NetworkFailure>());
      expect(failure?.message, 'connection refused');
    });

    test('maps a timeout with no message to NetworkFailure', () {
      expect(toFailure(TimeoutException(null)), isA<NetworkFailure>());
    });

    test('maps bad JSON to ValidationFailure', () {
      final failure = toFailure(const FormatException('bad json'));

      expect(failure, isA<ValidationFailure>());
      expect(failure?.message, 'bad json');
    });

    test('leaves a StateError unclassified without startup context', () {
      final failure = toFailure(StateError('Sidecar exited during startup'));

      expect(failure, isNull);
    });

    test('leaves a process error unclassified without startup context', () {
      expect(toFailure(ProcessException('python', [])), isNull);
    });

    test('maps an unmapped error to null', () {
      final failure = toFailure(ArgumentError('x'));

      expect(failure, isNull);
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

  group('messageFor', () {
    test('shows a mapped failure its own message, without the type name', () {
      expect(messageFor(const SidecarException(503, 'boom')), 'boom');
    });

    test('falls back to the error text when it has no classification', () {
      expect(messageFor(StateError('bad state')), 'Bad state: bad state');
    });
  });

  test('Failure.toString names the type and the message', () {
    expect(
      const NetworkFailure(message: 'connection refused').toString(),
      'NetworkFailure: connection refused',
    );
  });
}
