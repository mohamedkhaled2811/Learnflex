import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  const Failure({required this.message});

  final String message;

  @override
  String toString() => "$runtimeType: $message";

  @override
  List<Object?> get props => [message];
}

final class ServerFailure extends Failure {
  const ServerFailure({required this.status, required super.message});

  final int status;

  @override
  List<Object?> get props => [status, message];
}

final class NetworkFailure extends Failure {
  const NetworkFailure({required super.message});
}

final class StartupFailure extends Failure {
  const StartupFailure({required super.message});
}

final class CacheFailure extends Failure {
  const CacheFailure({required super.message});
}

final class ValidationFailure extends Failure {
  const ValidationFailure({required super.message});
}

final class CancelledFailure extends Failure {
  const CancelledFailure({required super.message});
}
