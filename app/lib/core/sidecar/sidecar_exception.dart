import 'dart:convert';

import 'package:equatable/equatable.dart';

/// A non-200 from the sidecar; [message] is FastAPI's `detail` when available.
class SidecarException extends Equatable implements Exception {
  const SidecarException(this.status, this.message);

  factory SidecarException.from(int status, String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['detail'] != null) {
        return SidecarException(status, decoded['detail'].toString());
      }
    } on FormatException {
      // Fall back to the response body.
    }

    return SidecarException(status, body);
  }

  final int status;
  final String message;

  @override
  String toString() => message;

  @override
  List<Object> get props => [status, message];
}
