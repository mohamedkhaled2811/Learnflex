import 'package:equatable/equatable.dart';

/// A folder the library reads videos from, its subfolders included.
class MediaFolder extends Equatable {
  const MediaFolder({required this.path, required this.name, this.count = 0});

  final String path;

  /// The folder's own name, which is its last path segment.
  final String name;

  /// How many videos it holds, its subfolders included.
  final int count;

  @override
  List<Object?> get props => [path, name, count];
}
