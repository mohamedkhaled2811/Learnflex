import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/settings/data/media_folder_api_repository.dart';
import 'package:learnflex/features/settings/domain/entities/media_folder.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

Map<String, dynamic> libraryWire(List<Map<String, dynamic>> folders) => {
  'folders': folders,
  'videos': <Object>[],
  'resume': null,
};

const films = MediaFolder(path: '/media/films', name: 'films', count: 12);

void main() {
  late FakeSidecar sidecar;
  late MediaFolderApiRepository repository;

  setUp(() {
    sidecar = FakeSidecar();
    repository = MediaFolderApiRepository(sidecar);
  });

  test('reads the folders the library reads', () async {
    when(() => sidecar.send('GET', '/library')).thenAnswer(
      (_) async => libraryWire([
        {'path': '/media/films', 'name': 'films', 'count': 12},
        {'path': '/media/shows', 'name': 'shows', 'count': 40},
      ]),
    );

    final result = await repository.folders();

    expect(result, isA<Right<Failure, List<MediaFolder>>>());
    expect((result as Right).value, [
      films,
      const MediaFolder(path: '/media/shows', name: 'shows', count: 40),
    ]);
  });

  test('adds a folder and answers the list it makes', () async {
    when(() => sidecar.send('POST', '/library/folders', any())).thenAnswer(
      (_) async => libraryWire([
        {'path': '/media/films', 'name': 'films', 'count': 12},
      ]),
    );

    final result = await repository.add('/media/films');

    expect(result, isA<Right<Failure, List<MediaFolder>>>());
    expect((result as Right).value, [films]);
  });

  test('removes a folder by path and answers the list it leaves', () async {
    when(() => sidecar.send('DELETE', '/library/folders?path=%2Fmedia%2Ffilms'))
        .thenAnswer((_) async => libraryWire([]));

    final result = await repository.remove('/media/films');

    expect(result, isA<Right<Failure, List<MediaFolder>>>());
    expect((result as Right).value, isEmpty);
  });

  test('a sidecar error arrives as a Failure', () async {
    when(() => sidecar.send('GET', '/library'))
        .thenThrow(const SidecarException(503, 'the sidecar is not ready'));

    expect(await repository.folders(), isA<Left<Failure, List<MediaFolder>>>());
  });
}
