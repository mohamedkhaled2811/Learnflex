import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/library/data/media_library_dto.dart';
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

Map<String, dynamic> libraryJson({
  List<Map<String, dynamic>> folders = const [
    {'path': '/films', 'name': 'films', 'count': 2},
  ],
  List<Map<String, dynamic>> videos = const [],
  Map<String, dynamic>? resume,
  bool probing = false,
}) => {'folders': folders, 'videos': videos, 'resume': resume, 'probing': probing};

void main() {
  group('a library', () {
    test('is the folders it reads and the videos they hold', () {
      final library = MediaLibraryDto.fromJson(
        libraryJson(
          folders: [
            {'path': '/films', 'name': 'films', 'count': 2},
            {'path': '/shows', 'name': 'shows', 'count': 40},
          ],
          videos: [videoJson()],
        ),
      ).toDomain();

      expect([for (final f in library.folders) f.name], ['films', 'shows']);
      expect(library.folders.last.count, 40);
      expect(library.videos.single.path, '/films/one.mkv');
      expect(library.resume, isNull);
    });

    test('has no videos and no folders until one is added', () {
      final library = MediaLibraryDto.fromJson(
        libraryJson(folders: [], videos: []),
      ).toDomain();

      expect(library.folders, isEmpty);
      expect(library.videos, isEmpty);
      expect(library.featured, isNull);
    });

    test('carries whether the sidecar is still measuring its videos', () {
      final probing = MediaLibraryDto.fromJson(
        libraryJson(probing: true),
      ).toDomain();
      final measured = MediaLibraryDto.fromJson(libraryJson()).toDomain();

      expect(probing.probing, isTrue);
      expect(measured.probing, isFalse);
    });
  });

  group('a video in the library', () {
    test('reads what the sidecar measured', () {
      final video = MediaLibraryDto.fromJson(
        libraryJson(videos: [videoJson(durationMs: 125000, positionMs: 30000)]),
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
      final video = MediaLibraryDto.fromJson(
        libraryJson(videos: [videoJson(durationMs: null)]),
      ).toDomain().videos.single;

      expect(video.duration, isNull);
      expect(video.left, isNull);
    });

    test('reads its status as where the learner got to', () {
      VideoStatus statusOf(String status) => MediaLibraryDto.fromJson(
        libraryJson(videos: [videoJson(status: status)]),
      ).toDomain().videos.single.status;

      expect(statusOf('progress'), VideoStatus.inProgress);
      expect(statusOf('watched'), VideoStatus.watched);
      expect(statusOf('new'), VideoStatus.unwatched);
      // A status this app does not know has not been watched.
      expect(statusOf('half-watched'), VideoStatus.unwatched);
    });

    test('carries the analysis counts once there are any', () {
      final json = videoJson()..addAll({'known_pct': 40, 'new_words': 12});
      final video = MediaLibraryDto.fromJson(libraryJson(videos: [json]))
          .toDomain()
          .videos
          .single;

      expect(video.knownPercent, 40);
      expect(video.newWords, 12);
    });

    test('carries the still the sidecar took', () {
      final withStill = videoJson()
        ..addAll({'thumbnail': '/data/thumbnails/one.jpg'});

      expect(
        MediaLibraryDto.fromJson(libraryJson(videos: [withStill]))
            .toDomain()
            .videos
            .single
            .thumbnail,
        '/data/thumbnails/one.jpg',
      );
      expect(
        MediaLibraryDto.fromJson(libraryJson(videos: [videoJson()]))
            .toDomain()
            .videos
            .single
            .thumbnail,
        isNull,
        reason: 'no still took, no still carried',
      );
    });
  });

  group('the video to resume', () {
    test('is the last one opened, and what is waiting after it', () {
      final library = MediaLibraryDto.fromJson(
        libraryJson(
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

      expect(library.resume?.path, '/films/one.mkv');
      expect(library.resume?.minutes, 6);
      expect(library.resume?.count, 2);
      expect(library.resumeVideo?.path, '/films/one.mkv');
      expect(library.featured?.path, '/films/one.mkv');
    });

    test('lists the words waiting, in the time they are heard', () {
      final resume = MediaLibraryDto.fromJson(
        libraryJson(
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
