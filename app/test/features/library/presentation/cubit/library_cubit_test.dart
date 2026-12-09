import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/media_library.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/library/domain/repositories/library_repository.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:mocktail/mocktail.dart';

class FakeLibrary extends Mock implements LibraryRepository {}

class FakeFolders extends Mock implements MediaFolderRepository {}

LibraryVideo video(String path) =>
    LibraryVideo(path: path, file: path.split('/').last, title: path);

const root = LibraryFolder(path: '/v', name: 'v');

void main() {
  test(
    'a folder a refresh collapsed leaves the trail, so the next one opens',
    () async {
      final library = FakeLibrary();
      final answers = [
        MediaLibrary(
          folders: const [root],
          videos: [
            video('/v/Dark/e1.mkv'),
            video('/v/Dark/e2.mkv'),
            video('/v/Heat/a.mkv'),
            video('/v/Heat/b.mkv'),
          ],
        ),
        MediaLibrary(
          folders: const [root],
          videos: [
            video('/v/Dark/e1.mkv'),
            video('/v/Heat/a.mkv'),
            video('/v/Heat/b.mkv'),
          ],
        ),
      ];
      var read = 0;
      when(library.library).thenAnswer((_) async => Right(answers[read++]));
      final cubit = LibraryCubit(library, AddMediaFolder(FakeFolders()));

      await cubit.refresh();
      cubit.open(cubit.state.folder.folderAt('/v/Dark')!);
      expect(cubit.state.folder.path, '/v/Dark');

      await cubit.refresh(); // Dark now holds one video: shown as that video
      expect(cubit.state.opened, isEmpty);

      cubit.open(cubit.state.folder.folderAt('/v/Heat')!);
      expect(cubit.state.folder.path, '/v/Heat');
      expect(cubit.state.trail, ['/v/Heat']);

      cubit.closeTo(0);
      expect(cubit.state.folder.entries.whereType<VideoFolder>(), hasLength(1));
    },
  );

  test(
    're-reads a library still being measured until the measurements land',
    () async {
      final library = FakeLibrary();
      final answers = [
        MediaLibrary(folders: const [root], probing: true),
        const MediaLibrary(folders: [root]),
      ];
      var read = 0;
      when(library.library).thenAnswer((_) async => Right(answers[read++]));
      final cubit = LibraryCubit(library, AddMediaFolder(FakeFolders()));

      await cubit.refresh();
      expect(cubit.state.library?.probing, isTrue);
      expect(read, 1);

      // The retry waits a second; wait it out rather than counting it.
      for (var waited = 0; waited < 100 && read < 2; waited++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }

      expect(read, 2);
      expect(cubit.state.library?.probing, isFalse);
      await cubit.close();
    },
  );
}
