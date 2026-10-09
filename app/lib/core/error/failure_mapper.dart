import 'dart:async';
import 'dart:io';

import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/sidecar.dart' show SidecarError;

/// Maps anything thrown into a [Failure]. The line between [ServerFailure] and
/// [NetworkFailure] is "did the sidecar answer?" (docs/DECISIONS.md).
/// Total: an unmapped error becomes a [NetworkFailure] carrying its `toString()`,
/// so this never throws. Idempotent: a [Failure] passes through unchanged.
Failure toFailure(Object error) {
  if (error is Failure) return error;

  return switch (error) {
    SidecarError(status: final status, message: final message) => ServerFailure(
      status: status,
      message: message,
    ),
    SocketException(message: final message) ||
    HttpException(message: final message) => NetworkFailure(message: message),
    TimeoutException(message: final message) => NetworkFailure(
      message: message ?? 'Request timed out',
    ),
    FormatException(message: final message) => ValidationFailure(
      message: message,
    ),
    ProcessException(message: final message) ||
    FileSystemException(message: final message) ||
    StateError(message: final message) => StartupFailure(message: message),
    _ => NetworkFailure(message: error.toString()),
  };
}
