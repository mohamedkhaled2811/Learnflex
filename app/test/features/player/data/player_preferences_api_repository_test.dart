import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/player/data/player_preferences_api_repository.dart';
import 'package:learnflex/features/player/domain/entities/player_preferences.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/settings_wire.dart';

class FakeSidecar extends Mock implements SidecarClient {}

void main() {
  late FakeSidecar sidecar;
  late PlayerPreferencesApiRepository preferences;

  setUp(() {
    sidecar = FakeSidecar();
    preferences = PlayerPreferencesApiRepository(sidecar);
  });

  test('reads the two settings the player keeps', () async {
    when(() => sidecar.send(any(), any(), any())).thenAnswer(
      (_) async => settingsWire(pauseOnUnknown: true, whisperModel: 'medium'),
    );

    final result = await preferences.load();

    final loaded = (result as Right<Failure, PlayerPreferences>).value;
    expect(loaded.pauseOnUnknown, isTrue);
    expect(loaded.whisperModel, 'medium');
  });

  test(
    'a store that will not answer is a failure of the kind it was',
    () async {
      when(() => sidecar.send('GET', '/settings'))
          .thenThrow(const SidecarException(503, 'the sidecar is not ready'));

      final result = await preferences.load();

      expect(
        result,
        const Left<Failure, PlayerPreferences>(
          ServerFailure(status: 503, message: 'the sidecar is not ready'),
        ),
      );
    },
  );

  test('a save sends only the field it was given', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => <String, dynamic>{});

    await preferences.save(pauseOnUnknown: true);

    verify(() => sidecar.send('PUT', '/settings', {'pause_on_unknown': true}))
        .called(1);
  });

  test('the model size travels on its own, under its own key', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => <String, dynamic>{});

    await preferences.save(whisperModel: 'large-v3');

    verify(
      () => sidecar.send('PUT', '/settings', {'whisper_model': 'large-v3'}),
    ).called(1);
  });
}
