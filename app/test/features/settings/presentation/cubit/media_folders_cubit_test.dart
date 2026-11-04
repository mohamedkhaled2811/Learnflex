import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:learnflex/features/settings/domain/usecases/load_media_folders.dart';
import 'package:learnflex/features/settings/domain/usecases/remove_media_folder.dart';
import 'package:learnflex/features/settings/presentation/cubit/media_folders_cubit.dart';
import 'package:mocktail/mocktail.dart';

class FakeFolders extends Mock implements MediaFolderRepository {}

const films = MediaFolder(path: '/media/films', name: 'films', count: 12);
const shows = MediaFolder(path: '/media/shows', name: 'shows', count: 40);

void main() {
  late FakeFolders folders;
  late MediaFoldersCubit cubit;

  setUp(() {
    folders = FakeFolders();
    cubit = MediaFoldersCubit(
      LoadMediaFolders(folders),
      AddMediaFolder(folders),
      RemoveMediaFolder(folders),
    );
  });

  tearDown(() => cubit.close());

  test('open reads the folders the library reads', () async {
    when(() => folders.folders()).thenAnswer((_) async => const Right([films]));

    await cubit.open();

    expect(cubit.state.loading, isFalse);
    expect(cubit.state.folders, [films]);
    expect(cubit.state.error, isNull);
  });

  test('a failed read says why and keeps the section empty', () async {
    when(() => folders.folders()).thenAnswer(
      (_) async => const Left(NetworkFailure(message: 'nothing is listening')),
    );

    await cubit.open();

    expect(cubit.state.loading, isFalse);
    expect(cubit.state.folders, isEmpty);
    expect(cubit.state.error, 'nothing is listening');
  });

  test(
    'adding a folder shows the folders the sidecar reads after it',
    () async {
      when(() => folders.folders())
          .thenAnswer((_) async => const Right([films]));
      when(() => folders.add('/media/shows'))
          .thenAnswer((_) async => const Right([films, shows]));
      await cubit.open();

      await cubit.add('/media/shows');

      expect(cubit.state.busy, isFalse);
      expect(cubit.state.folders, [films, shows]);
    },
  );

  test('removing a folder drops it and clears an earlier error', () async {
    when(() => folders.folders()).thenAnswer((_) async => const Right([films]));
    when(() => folders.remove('/media/shows'))
        .thenAnswer((_) async => const Right([films]));
    await cubit.open();

    await cubit.remove('/media/shows');

    expect(cubit.state.folders, [films]);
    expect(cubit.state.error, isNull);
  });

  test('a failed add keeps the list and says why', () async {
    when(() => folders.folders()).thenAnswer((_) async => const Right([films]));
    when(() => folders.add('/media/shows')).thenAnswer(
      (_) async =>
          const Left(ServerFailure(status: 422, message: 'not a folder')),
    );
    await cubit.open();

    await cubit.add('/media/shows');

    expect(cubit.state.folders, [films]);
    expect(cubit.state.error, 'not a folder');
    expect(cubit.state.busy, isFalse);
  });
}
