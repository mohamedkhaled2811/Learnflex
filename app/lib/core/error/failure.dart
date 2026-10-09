import 'package:equatable/equatable.dart';

/// An error the app can act on, mapped from whatever was thrown (docs/DECISIONS.md).
/// Sealed, so the set closes here and every boundary can switch over all of it.
sealed class Failure extends Equatable {
  const Failure({required this.message});

  final String message;

  @override
  String toString() => "$runtimeType: $message";

  @override
  List<Object?> get props => [message];
}

/// The sidecar answered with a non-2xx. [status] is that code: 401, 404, 409, 422,
/// 5xx… What it means is the caller's business, so it is kept rather than folded
/// into one generic failure.
final class ServerFailure extends Failure {
  const ServerFailure({required this.status, required super.message});

  final int status;

  @override
  List<Object?> get props => [status, message];
}

/// The sidecar never answered: nothing listening, DNS failed, the connection
/// died, or the request timed out. No status, because there was no reply.
final class NetworkFailure extends Failure {
  const NetworkFailure({required super.message});
}

/// The sidecar could not start: it exited during startup, `/health` never came
/// back, `sidecar/main.py` is missing, or the interpreter could not be launched.
final class StartupFailure extends Failure {
  const StartupFailure({required super.message});
}

/// A stored thing could not be read or written (no producer yet).
final class CacheFailure extends Failure {
  const CacheFailure({required super.message});
}

/// A payload was not the JSON the app expects, so it could not be parsed or read.
final class ValidationFailure extends Failure {
  const ValidationFailure({required super.message});
}

/// Work was cancelled before it finished. No producer yet.
final class CancelledFailure extends Failure {
  const CancelledFailure({required super.message});
}
