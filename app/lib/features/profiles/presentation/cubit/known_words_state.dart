import 'package:equatable/equatable.dart';

/// Marking a list of words known: whether it is still running, and why it failed.
class KnownWordsState extends Equatable {
  const KnownWordsState({this.busy = false, this.error});

  final bool busy;
  final String? error;

  @override
  List<Object?> get props => [busy, error];
}
