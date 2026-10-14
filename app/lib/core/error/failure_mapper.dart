import 'dart:async';
import 'dart:io';

import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/error/sidecar_startup_exception.dart';

/// Returns a Failure only when this error has a known, general classification.
/// A null result means the caller needs to handle or report an unexpected error.
Failure? toFailure(Object error) {
  if (error is Failure) return error;

  return switch (error) {
    SidecarException(status: final status, message: final message) =>
      ServerFailure(status: status, message: message),
    SidecarStartupException(message: final message) => StartupFailure(
      message: message,
    ),
    SocketException(message: final message) ||
    HttpException(message: final message) => NetworkFailure(message: message),
    // A transport failure carries its own text, like the sidecar's errors do:
    // the data layer has no `BuildContext` to read a translated line from.
    TimeoutException(message: final message) => NetworkFailure(
      message: message ?? 'Request timed out',
    ),
    FormatException(message: final message) => ValidationFailure(
      message: message,
    ),
    _ => null,
  };
}

/// The message to show for [error]: a mapped [Failure]'s own message, or the
/// error's text when it matches no known kind.
String messageFor(Object error) => toFailure(error)?.message ?? '$error';
