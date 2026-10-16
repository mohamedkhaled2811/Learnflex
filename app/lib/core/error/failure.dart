import 'package:equatable/equatable.dart';

/// A known failure the app can act on.
sealed class Failure extends Equatable {
  const Failure({required this.message});

  final String message;

  @override
  String toString() => "$runtimeType: $message";

  @override
  List<Object?> get props => [message];
}

/// The sidecar answered with a non-2xx; [status] is that code.
final class ServerFailure extends Failure {
  const ServerFailure({required this.status, required super.message});

  final int status;

  @override
  List<Object?> get props => [status, message];
}

/// The sidecar never answered: nothing listening, DNS failed, or the request
/// timed out. No status, because there was no reply.
final class NetworkFailure extends Failure {
  const NetworkFailure({required super.message});
}

/// The sidecar could not start: it exited during startup, `/health` never came
/// back, `sidecar/main.py` is missing, or the interpreter could not be launched.
final class StartupFailure extends Failure {
  const StartupFailure({required super.message});
}

/// A stored thing could not be read or written.
final class CacheFailure extends Failure {
  const CacheFailure({required super.message});
}

/// A payload was not the JSON the app expects, so it could not be parsed or read.
final class ValidationFailure extends Failure {
  const ValidationFailure({required super.message});
}

/// Work was cancelled before it finished.
final class CancelledFailure extends Failure {
  const CancelledFailure({required super.message});
}

/// An error that matched no known kind: a bug rather than a state the app knows
/// how to answer. Its message is the error's own text, as a screen would have
/// shown it.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure({required super.message});
}
