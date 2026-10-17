import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/library/data/library_folder_dto.dart';
import 'package:learnflex/features/library/domain/entities/library_folder.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';

Map<String, dynamic> videoJson({
  String path = '/films/one.mkv',
  String status = 'new',
  int? durationMs = 60000,
  int positionMs = 0,
}) => {
  'path': path,
  'file': path.split('/').last,
  'title': 'one',
  'episode': null,
  'duration_ms': durationMs,
  'position_ms': positionMs,
  'status': status,
  'subtitles': <String>['EN'],
  'has_subtitles': true,
  'known_pct': null,
  'new_words': null,
  'saved_words': 0,
};

Map<String, dynamic> folderJson({
  Map<String, dynamic>? parent,
  List<Map<String, dynamic>> videos = const [],
  Map<String, dynamic>? resume,
}) => {
  'path': '/films/season 1',
  'name': 'season 1',
  'parent': parent,
  'siblings': <Map<String, dynamic>>[
    {'path': '/films/season 1', 'name': 'season 1', 'count': 2},
  ],
  'children': <Map<String, dynamic>>[],
  'videos': videos,
  'resume': resume,
};

void main() {
  group('a folder', () {
    test('is its path, its name and the folders around it', () {
      final folder = LibraryFolderDto.fromJson(
        folderJson(parent: {'path': '/films', 'name': 'films'}),
      ).toDomain();

      expect(folder.path, '/films/season 1');
      expect(folder.name, 'season 1');
      expect(folder.parent?.path, '/films');
      expect(
        folder.parent?.count,
        0,
        reason:
            'the sidecar counts only the '
            'siblings and the children, never the folder above',
      );
      expect(folder.siblings.single.count, 2);
      expect(folder.children, isEmpty);
      expect(folder.videos, isEmpty);
      expect(folder.resume, isNull);
    });

    test('counts the siblings it is given', () {
      final folder = LibraryFolderDto.fromJson(
        folderJson(parent: {'path': '/films', 'name': 'films'}),
      ).toDomain();

      expect(folder.siblings, [
        const FolderLink(path: '/films/season 1', name: 'season 1', count: 2),
      ]);
    });
  });

  group('a video in a folder', () {
    test('reads what the sidecar measured', () {
      final video = LibraryFolderDto.fromJson(
        folderJson(videos: [videoJson(durationMs: 125000, positionMs: 30000)]),
      ).toDomain().videos.single;

      expect(video.path, '/films/one.mkv');
      expect(video.file, 'one.mkv');
      expect(video.title, 'one');
      expect(video.duration, const Duration(milliseconds: 125000));
      expect(video.position, const Duration(seconds: 30));
      expect(video.subtitles, ['EN']);
      expect(video.hasSubtitles, isTrue);
      expect(video.savedWords, 0);
    });

    test('has no duration when ffprobe could not read one', () {
      final video = LibraryFolderDto.fromJson(
        folderJson(videos: [videoJson(durationMs: null)]),
      ).toDomain().videos.single;

      expect(video.duration, isNull);
      expect(video.left, isNull);
    });

    test('reads its status as where the learner got to', () {
      VideoStatus statusOf(String status) => LibraryFolderDto.fromJson(
        folderJson(videos: [videoJson(status: status)]),
      ).toDomain().videos.single.status;

      expect(statusOf('progress'), VideoStatus.inProgress);
      expect(statusOf('watched'), VideoStatus.watched);
      expect(statusOf('new'), VideoStatus.unwatched);
      // A status this app does not know has not been watched.
      expect(statusOf('half-watched'), VideoStatus.unwatched);
    });

    test('carries the analysis counts once there are any', () {
      final json = videoJson()..addAll({'known_pct': 40, 'new_words': 12});
      final video = LibraryFolderDto.fromJson(folderJson(videos: [json]))
          .toDomain()
          .videos
          .single;

      expect(video.knownPercent, 40);
      expect(video.newWords, 12);
    });

    test('takes its still from this machine, which is not on the wire', () {
      final video = LibraryFolderDto.fromJson(
        folderJson(videos: [videoJson(path: '/films/one.mkv')]),
        thumbnailOf: (path) => '/thumbs/${path.hashCode}.png',
      ).toDomain().videos.single;

      expect(video.thumbnail, isNotNull);
      expect(
        LibraryFolderDto.fromJson(
          folderJson(videos: [videoJson(path: '/films/one.mkv')]),
        ).toDomain().videos.single.thumbnail,
        isNull,
        reason: 'no lookup, no still',
      );
    });
  });

  group('the video to resume', () {
    test('is the last one opened, and what is waiting after it', () {
      final resume = LibraryFolderDto.fromJson(
        folderJson(
          videos: [videoJson(status: 'progress', positionMs: 30000)],
          resume: {
            'path': '/films/one.mkv',
            'upcoming': {
              'minutes': 6,
              'count': 2,
              'words': [
                {
                  'term': 'ruthless',
                  'translation': 'قاسٍ',
                  'type': 'word',
                  'at_ms': 45000,
                },
                {
                  'term': 'call it a day',
                  'type': 'phrasal_verb',
                  'at_ms': 60000,
                },
              ],
            },
          },
        ),
      ).toDomain();

      expect(resume.resume?.path, '/films/one.mkv');
      expect(resume.resume?.minutes, 6);
      expect(resume.resume?.count, 2);
      expect(resume.resumeVideo?.path, '/films/one.mkv');
    });

    test('lists the words waiting, in the time they are heard', () {
      final resume = LibraryFolderDto.fromJson(
        folderJson(
          resume: {
            'path': '/films/one.mkv',
            'upcoming': {
              'minutes': 6,
              'count': 2,
              'words': [
                {
                  'term': 'ruthless',
                  'translation': 'قاسٍ',
                  'type': 'word',
                  'at_ms': 45000,
                },
                {
                  'term': 'call it a day',
                  'type': 'phrasal_verb',
                  'at_ms': 60000,
                },
              ],
            },
          },
        ),
      ).toDomain().resume!;

      expect(resume.words, [
        const UpcomingWord(
          term: 'ruthless',
          translation: 'قاسٍ',
          type: 'word',
          at: Duration(seconds: 45),
        ),
        const UpcomingWord(
          term: 'call it a day',
          translation: '',
          type: 'phrasal_verb',
          at: Duration(minutes: 1),
        ),
      ]);
      expect(resume.words.last.isExpression, isTrue);
    });

    test('a word with no translation yet is still a word waiting', () {
      final word = UpcomingWordDto.fromJson(const {
        'term': 'ruthless',
        'type': 'word',
        'at_ms': 1000,
      }).toDomain();

      expect(word.translation, isEmpty);
    });
  });
}
