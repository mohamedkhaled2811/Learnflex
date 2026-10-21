import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/media_library.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';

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

  test('a library of numbered episodes is a series', () {
    LibraryVideo episode(int n) => LibraryVideo(
      path: '/media/shows/S01E0$n.mkv',
      file: 'S01E0$n.mkv',
      title: 'S01E0$n',
      episode: n,
    );

    expect(MediaLibrary(videos: [episode(1), episode(2)]).isSeries, isTrue);
    expect(
      MediaLibrary(videos: [episode(1), video('/media/shows/film.mkv')])
          .isSeries,
      isFalse,
    );
    expect(const MediaLibrary().isSeries, isFalse);
  });
}
