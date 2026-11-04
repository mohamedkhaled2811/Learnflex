import 'package:learnflex/features/settings/domain/entities/media_folder.dart';

/// One folder the library reads, as `GET /library` lists it.
class MediaFolderDto {
  const MediaFolderDto({
    required this.path,
    required this.name,
    this.count = 0,
  });

  factory MediaFolderDto.fromJson(Map<String, dynamic> json) => MediaFolderDto(
    path: json['path'] as String,
    name: json['name'] as String,
    count: json['count'] as int? ?? 0,
  );

  /// The `folders` list of a library answer.
  static List<MediaFolderDto> listFromJson(Map<String, dynamic> json) => [
    for (final folder in json['folders'] as List)
      MediaFolderDto.fromJson(folder as Map<String, dynamic>),
  ];

  final String path;
  final String name;
  final int count;

  MediaFolder toDomain() => MediaFolder(path: path, name: name, count: count);
}
