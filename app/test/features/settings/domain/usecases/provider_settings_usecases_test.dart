import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/connection_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/load_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/save_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/test_connection.dart';
import 'package:mocktail/mocktail.dart';

class FakeSettings extends Mock implements SettingsRepository {}

const stored = ProviderSettings(
  preset: ProviderPreset.lmStudio,
  baseUrl: 'http://localhost:1234/v1',
  analysisModel: 'qwen3',
  chatModel: '',
  apiKeySet: true,
);

void main() {
  late FakeSettings settings;
  late LoadProviderSettings load;
  late SaveProviderSettings save;
  late TestConnection connection;

  setUpAll(() => registerFallbackValue(const ProviderSettings(baseUrl: '')));

  setUp(() {
    settings = FakeSettings();
    load = LoadProviderSettings(settings);
    save = SaveProviderSettings(settings);
    connection = TestConnection(settings);
  });

  test('load asks for what is stored', () async {
    when(() => settings.load()).thenAnswer((_) async => const Right(stored));

    expect(await load(), const Right(stored));
    verify(settings.load).called(1);
  });

  test('load passes a failure through untouched', () async {
    when(settings.load).thenAnswer(
      (_) async => const Left(ServerFailure(status: 503, message: 'down')),
    );

    expect(await load(), isA<Left<Failure, ProviderSettings>>());
  });

  test('save hands over the settings and the key it was given', () async {
    when(() => settings.save(any(), apiKey: any(named: 'apiKey')))
        .thenAnswer((_) async => const Right(stored));

    await save(const ProviderSettings(baseUrl: 'http://x/v1'), apiKey: 'sk-1');

    verify(
      () => settings.save(
        const ProviderSettings(baseUrl: 'http://x/v1'),
        apiKey: 'sk-1',
      ),
    ).called(1);
  });

  test('save leaves the key alone when there is none to give', () async {
    when(() => settings.save(any(), apiKey: any(named: 'apiKey')))
        .thenAnswer((_) async => const Right(stored));

    await save(const ProviderSettings(baseUrl: 'http://x/v1'));

    verify(() => settings.save(any(), apiKey: null)).called(1);
  });

  test('connection asks the server named, with no model and no key', () async {
    when(
      () => settings.test(
        baseUrl: any(named: 'baseUrl'),
        apiKey: any(named: 'apiKey'),
        model: any(named: 'model'),
      ),
    ).thenAnswer(
      (_) async => const Right(ConnectionTest(ok: true, models: ['a', 'b'])),
    );

    expect(
      await connection(baseUrl: 'http://localhost:11434/v1'),
      const Right(ConnectionTest(ok: true, models: ['a', 'b'])),
    );
    verify(
      () => settings.test(
        baseUrl: 'http://localhost:11434/v1',
        apiKey: null,
        model: null,
      ),
    ).called(1);
  });

  test('connection passes the model and the key it was given', () async {
    when(
      () => settings.test(
        baseUrl: any(named: 'baseUrl'),
        apiKey: any(named: 'apiKey'),
        model: any(named: 'model'),
      ),
    ).thenAnswer((_) async => const Right(ConnectionTest(ok: false)));

    expect(
      await connection(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: 'sk-1',
        model: 'gpt-4o',
      ),
      const Right(ConnectionTest(ok: false)),
    );
    verify(
      () => settings.test(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: 'sk-1',
        model: 'gpt-4o',
      ),
    ).called(1);
  });
}
