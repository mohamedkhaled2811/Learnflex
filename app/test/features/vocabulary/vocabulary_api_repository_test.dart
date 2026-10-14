import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/vocabulary/data/vocabulary_api_repository.dart';
import 'package:learnflex/features/vocabulary/domain/vocabulary_filter.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

void main() {
  late FakeSidecar sidecar;
  late VocabularyApiRepository repository;

  setUp(() {
    sidecar = FakeSidecar();
    repository = VocabularyApiRepository(sidecar);
  });

  test('the filter becomes the query the sidecar expects', () async {
    when(() => sidecar.send(any(), any()))
        .thenAnswer((_) async => {'entries': <dynamic>[], 'total': 0});

    await repository.search(
      const VocabularyFilter(query: 'boss', status: 'known', sort: 'due'),
      limit: 50,
      offset: 100,
    );

    final path =
        verify(() => sidecar.send('GET', captureAny())).captured.single
            as String;
    expect(path, startsWith('/vocabulary?'));
    expect(path, contains('q=boss'));
    expect(path, contains('status=known'));
    expect(path, contains('sort=due'));
    expect(path, contains('limit=50'));
    expect(path, contains('offset=100'));
    // Filters left unset are not in the query at all.
    expect(path, isNot(contains('kind=')));
    expect(path, isNot(contains('media_id=')));
    expect(path, isNot(contains('since=')));
  });

  test('a filter with nothing set asks for the newest page', () async {
    when(() => sidecar.send(any(), any()))
        .thenAnswer((_) async => {'entries': <dynamic>[], 'total': 0});

    await repository.search(const VocabularyFilter(), limit: 50, offset: 0);

    final path =
        verify(() => sidecar.send('GET', captureAny())).captured.single
            as String;
    expect(path, contains('sort=newest'));
    expect(path, isNot(contains('q=')));
  });

  test('a sidecar error arrives as a Failure the cubit can read', () async {
    when(() => sidecar.send(any(), any()))
        .thenThrow(const SidecarException(503, 'the sidecar is not ready'));

    expect(
      () => repository.search(const VocabularyFilter(), limit: 50, offset: 0),
      throwsA(
        isA<ServerFailure>()
            .having((f) => f.status, 'status', 503)
            .having((f) => f.message, 'message', 'the sidecar is not ready'),
      ),
    );
  });
}
