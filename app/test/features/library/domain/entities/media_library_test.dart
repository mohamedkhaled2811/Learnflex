import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/media_library.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';

LibraryVideo video(String path, {VideoStatus status = VideoStatus.unwatched}) =>
    LibraryVideo(
      path: path,
      file: path.split('/').last,
      title: path,
      status: status,
    );

const films = LibraryFolder(path: '/media/films', name: 'films', count: 2);
const shows = LibraryFolder(path: '/media/shows', name: 'shows', count: 40);

void main() {
  test('the featured video is the one to resume', () {
    final library = MediaLibrary(
      folders: const [films],
      videos: [
        video('/media/films/a.mkv'),
        video('/media/films/b.mkv', status: VideoStatus.inProgress),
      ],
      resume: const ResumePoint(
        path: '/media/films/b.mkv',
        minutes: 6,
        count: 0,
      ),
    );

    expect(library.featured?.path, '/media/films/b.mkv');
  });

  test('without one to resume, the featured video is the first unwatched', () {
    final library = MediaLibrary(
      folders: const [films],
      videos: [
        video('/media/films/a.mkv', status: VideoStatus.watched),
        video('/media/films/b.mkv'),
      ],
    );

    expect(library.featured?.path, '/media/films/b.mkv');
  });

  test('a library whose videos are all watched features the first one', () {
    final library = MediaLibrary(
      folders: const [films],
      videos: [video('/media/films/a.mkv', status: VideoStatus.watched)],
    );

    expect(library.featured?.path, '/media/films/a.mkv');
  });

  test('it says which added folder a video came from', () {
    const library = MediaLibrary(folders: [films, shows]);

    expect(library.folderOf('/media/shows/one.mkv'), shows);
    expect(library.folderOf('/media/films/season/one.mkv'), films);
    expect(
      library.folderOf('/elsewhere/one.mkv'),
      isNull,
      reason: 'no folder added that reads it',
    );
    expect(
      library.folderOf('/media/films2/one.mkv'),
      isNull,
      reason: 'a folder whose path starts the same is not the folder',
    );
  });

  group('the shelf', () {
    List<String> paths(List<LibraryEntry> entries) => [
      for (final e in entries)
        switch (e) {
          VideoEntry(:final video) => video.path,
          VideoFolder(:final path) => 'folder $path',
        },
    ];

    test('lists a video straight inside an added folder as itself', () {
      final library = MediaLibrary(
        folders: const [films],
        videos: [video('/media/films/a.mkv'), video('/media/films/b.mkv')],
      );

      expect(paths(library.shelf.entries), [
        '/media/films/a.mkv',
        '/media/films/b.mkv',
      ]);
    });

    test('lists a subfolder holding one video as that video', () {
      final library = MediaLibrary(
        folders: const [films],
        videos: [
          video('/media/films/Dune (2021)/dune.mkv'),
          video('/media/films/Heat/extras/heat.mkv'),
        ],
      );

      expect(paths(library.shelf.entries), [
        '/media/films/Dune (2021)/dune.mkv',
        '/media/films/Heat/extras/heat.mkv',
      ]);
    });

    test('lists a subfolder holding more than one video as a folder, and its '
        'own subfolders the same way', () {
      final library = MediaLibrary(
        folders: const [shows],
        videos: [
          video('/media/shows/Dark/S1/e1.mkv'),
          video('/media/shows/Dark/S1/e2.mkv'),
          video('/media/shows/Dark/S2/e1.mkv'),
          video('/media/shows/Dark/trailer.mkv'),
          video('/media/shows/film.mkv'),
        ],
      );

      final shelf = library.shelf;
      expect(paths(shelf.entries), [
        'folder /media/shows/Dark',
        '/media/shows/film.mkv',
      ]);
      final dark = shelf.folderAt('/media/shows/Dark')!;
      expect(dark.name, 'Dark');
      expect(dark.videos, hasLength(4));
      expect(paths(dark.entries), [
        'folder /media/shows/Dark/S1',
        '/media/shows/Dark/S2/e1.mkv',
        '/media/shows/Dark/trailer.mkv',
      ]);
    });

    test('opens past a lone subfolder straight to the videos', () {
      final library = MediaLibrary(
        folders: const [shows],
        videos: [
          video('/media/shows/Dark/Season 1/e1.mkv'),
          video('/media/shows/Dark/Season 1/e2.mkv'),
        ],
      );

      final dark = library.shelf.entries.single as VideoFolder;
      expect(dark.names, ['Dark', 'Season 1']);
      expect(dark.path, '/media/shows/Dark/Season 1');
      expect(dark.entries, hasLength(2));
    });

    test('keeps same-named subfolders of two added folders apart', () {
      final library = MediaLibrary(
        folders: const [films, shows],
        videos: [
          video('/media/films/new/a.mkv'),
          video('/media/films/new/b.mkv'),
          video('/media/shows/new/a.mkv'),
          video('/media/shows/new/b.mkv'),
        ],
      );

      expect(paths(library.shelf.entries), [
        'folder /media/films/new',
        'folder /media/shows/new',
      ]);
    });

    test('reads paths written with backslashes', () {
      const root = LibraryFolder(path: r'D:\media', name: 'media');
      final library = MediaLibrary(
        folders: const [root],
        videos: [
          video(r'D:\media\Dark\e1.mkv'),
          video(r'D:\media\Dark\e2.mkv'),
        ],
      );

      final dark = library.shelf.entries.single as VideoFolder;
      expect(dark.name, 'Dark');
      expect(dark.path, r'D:\media\Dark');
    });
  });

  test('reads a folder that already ends in a separator, such as a drive', () {
    for (final (rootPath, file) in [
      (r'C:\', r'C:\Dark\e1.mkv'),
      ('/', '/Dark/e1.mkv'),
    ]) {
      final library = MediaLibrary(
        folders: [LibraryFolder(path: rootPath, name: rootPath)],
        videos: [video(file), video(file.replaceFirst('e1', 'e2'))],
      );

      expect(library.folderOf(file)?.path, rootPath);
      final dark = library.shelf.entries.single as VideoFolder;
      expect(dark.name, 'Dark');
    }
  });

  test('a folder of numbered episodes is a series', () {
    LibraryVideo episode(int n) => LibraryVideo(
      path: '/media/shows/S01E0$n.mkv',
      file: 'S01E0$n.mkv',
      title: 'S01E0$n',
      episode: n,
    );
    VideoFolder of(List<LibraryVideo> videos) => VideoFolder(
      path: '/media/shows',
      entries: [for (final v in videos) VideoEntry(v)],
      videos: videos,
    );

    expect(of([episode(1), episode(2)]).isSeries, isTrue);
    expect(of([episode(1), video('/media/shows/film.mkv')]).isSeries, isFalse);
    expect(const VideoFolder(path: '').isSeries, isFalse);
  });

  test('a folder says what was watched, what is next and what is known', () {
    final videos = [
      video('/a.mkv', status: VideoStatus.watched),
      video('/b.mkv'),
      video('/c.mkv', status: VideoStatus.inProgress),
    ];
    final folder = VideoFolder(
      path: '/',
      names: const ['x'],
      entries: [for (final v in videos) VideoEntry(v)],
      videos: videos,
    );

    expect(folder.watched, 1);
    expect(folder.next?.path, '/c.mkv', reason: 'in progress comes first');
    expect(folder.knownPercent, isNull);
  });
}
