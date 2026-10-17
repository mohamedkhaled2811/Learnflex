import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/player/domain/usecases/seek_by.dart';
import 'package:mocktail/mocktail.dart';

class FakeVideoPlayer extends Mock implements VideoPlayerRepository {}

void main() {
  late FakeVideoPlayer player;
  late Duration at;

  setUpAll(() => registerFallbackValue(Duration.zero));

  setUp(() {
    player = FakeVideoPlayer();
    at = const Duration(minutes: 10);
    when(() => player.positionNow).thenAnswer((_) => at);
    when(() => player.seek(any())).thenAnswer((invocation) async {
      at = invocation.positionalArguments.first as Duration;
    });
  });

  test('moves playback by the step it is given', () async {
    await SeekBy(player)(const Duration(seconds: -5));

    expect(at, const Duration(minutes: 9, seconds: 55));
  });

  test('does not run off the start of the file', () async {
    at = const Duration(seconds: 2);

    await SeekBy(player)(const Duration(seconds: -5));

    expect(at, Duration.zero);
  });
}
