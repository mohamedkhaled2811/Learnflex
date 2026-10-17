import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/word_cards/data/deck_api_repository.dart';
import 'package:learnflex/features/word_cards/domain/entities/deck.dart';
import 'package:learnflex/features/word_cards/domain/entities/word_card.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

void main() {
  late FakeSidecar sidecar;
  late DeckApiRepository deck;

  setUp(() {
    sidecar = FakeSidecar();
    deck = DeckApiRepository(sidecar);
  });

  test('start asks for the deck of one source', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => {'deck_id': 7, 'status': 'preparing'});

    expect(
      await deck.start(3),
      const Right(DeckStart(deckId: 7, status: DeckStatus.preparing)),
    );
    verify(() => sidecar.send('POST', '/decks/start', {'source_id': 3}))
        .called(1);
  });

  test('snapshot carries the status, the progress and the cards', () async {
    when(() => sidecar.send(any(), any())).thenAnswer(
      (_) async => {
        'status': 'quiz',
        'progress': 0.5,
        'cards': <Map<String, dynamic>>[],
        'comprehension': {
          'total': 120,
          'unknown': {'reckless': 2},
        },
      },
    );

    expect(
      await deck.snapshot(7),
      const Right(
        DeckSnapshot(
          status: DeckStatus.quiz,
          progress: 0.5,
          comprehension: Comprehension(total: 120, rare: {'reckless': 2}),
        ),
      ),
    );
    verify(() => sidecar.send('GET', '/decks/7/cards')).called(1);
  });

  test('a snapshot with no comprehension is still a snapshot', () async {
    when(() => sidecar.send(any(), any())).thenAnswer(
      (_) async => {
        'status': 'preparing',
        'progress': 0.0,
        'cards': <Map<String, dynamic>>[],
      },
    );

    expect(
      await deck.snapshot(7),
      const Right(DeckSnapshot(status: DeckStatus.preparing, progress: 0)),
    );
  });

  group('events', () {
    test('one line of the stream is one value', () async {
      when(() => sidecar.events(any())).thenAnswer(
        (_) => Stream.fromIterable([
          {'type': 'progress', 'progress': 0.25},
          {'type': 'status', 'status': 'done'},
        ]),
      );

      expect(await deck.events(7).toList(), const [
        Right<Failure, DeckEvent>(DeckProgress(0.25)),
        Right<Failure, DeckEvent>(DeckStatusChanged(status: DeckStatus.done)),
      ]);
    });

    test('a status event with no status of its own keeps it absent', () async {
      when(() => sidecar.events(any())).thenAnswer(
        (_) => Stream.fromIterable([
          {'type': 'status'},
        ]),
      );

      expect(await deck.events(7).toList(), const [
        Right<Failure, DeckEvent>(DeckStatusChanged()),
      ]);
    });

    test(
      'a stream that breaks is a failure on the stream, not a throw',
      () async {
        when(() => sidecar.events(any())).thenAnswer(
          (_) => Stream<Map<String, dynamic>>.multi((stream) {
            stream.add(const {'type': 'progress', 'progress': 0.1});
            stream.addError(
              const SidecarException(503, 'the sidecar is not ready'),
            );
            stream.close();
          }),
        );

        final answers = await deck.events(7).toList();

        expect(
          answers.first,
          const Right<Failure, DeckEvent>(DeckProgress(0.1)),
        );
        expect(answers.last, isA<Left<Failure, DeckEvent>>());
      },
    );
  });

  test('translate asks the sidecar to translate the unknown cards', () async {
    when(() => sidecar.send(any(), any())).thenAnswer((_) async => {});

    expect(await deck.translate(7), const Right(unit));
    verify(() => sidecar.send('POST', '/decks/7/translate')).called(1);
  });

  test('cancel stops the job and nothing else', () async {
    when(() => sidecar.send(any(), any())).thenAnswer((_) async => {});

    expect(await deck.cancel(7), const Right(unit));
    verify(() => sidecar.send('POST', '/decks/7/cancel')).called(1);
  });

  test('answer sends the name the sidecar stores', () async {
    when(() => sidecar.send(any(), any(), any())).thenAnswer((_) async => {});

    expect(await deck.answer('reckless', WordStatus.known), const Right(unit));
    verify(
      () => sidecar.send('POST', '/words/status', {
        'lemma': 'reckless',
        'status': 'known',
      }),
    ).called(1);
  });

  test('a sidecar error arrives as a Failure', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenThrow(const SidecarException(500, 'Internal Server Error'));

    expect(
      await deck.start(3),
      const Left(ServerFailure(status: 500, message: 'Internal Server Error')),
    );
  });
}
