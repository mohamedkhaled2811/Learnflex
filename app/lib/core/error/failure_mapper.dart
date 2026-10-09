import 'dart:async';
import 'dart:io';

import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/sidecar.dart' show SidecarError;

/// Returns a Failure only when this error has a known, general classification.
/// A null result means the caller needs to handle or report an unexpected error.
Failure? toFailure(Object error) {
  if (error is Failure) return error;

  return switch (error) {
    SidecarError(status: final status, message: final message) => ServerFailure(status: status, message: message),
    SocketException(message: final message) ||
    HttpException(message: final message) => NetworkFailure(message: message),
    TimeoutException(message: final message) => NetworkFailure(message: message ?? 'Request timed out'),
    FormatException(message: final message) => ValidationFailure(message: message),
    ProcessException(message: final message) ||
    FileSystemException(message: final message) ||
    StateError(message: final message) => StartupFailure(message: message),
    _ => null,
  };
}
