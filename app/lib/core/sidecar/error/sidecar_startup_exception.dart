import 'package:equatable/equatable.dart';

class SidecarStartupException extends Equatable implements Exception {
  const SidecarStartupException(this.message);

  final String message;

  @override
  String toString() => message;

  @override
  List<Object> get props => [message];
}
