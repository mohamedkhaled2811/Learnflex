import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/settings/data/provider_settings_api_repository.dart';
import 'package:learnflex/features/settings/domain/entities/connection_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/settings_wire.dart';

class FakeSidecar extends Mock implements SidecarClient {}

void main() {
  late FakeSidecar sidecar;
  late ProviderSettingsApiRepository repository;

  setUp(() {
    sidecar = FakeSidecar();
    repository = ProviderSettingsApiRepository(sidecar);
  });

  group('load', () {
    test('reads the stored settings', () async {
      when(() => sidecar.send(any(), any()))
          .thenAnswer((_) async => settingsWire());

      expect(
        await repository.load(),
        const Right(
          ProviderSettings(
            preset: ProviderPreset.ollama,
            baseUrl: 'http://localhost:11434/v1',
          ),
        ),
      );
    });

    test('a preset name the app does not write is a custom one', () async {
      when(() => sidecar.send(any(), any()))
          .thenAnswer((_) async => settingsWire(preset: 'nope'));

      expect(
        await repository.load(),
        const Right(
          ProviderSettings(
            preset: ProviderPreset.custom,
            baseUrl: 'http://localhost:11434/v1',
          ),
        ),
      );
    });

    test('a key comes back as whether there is one, never as a key', () async {
      when(() => sidecar.send(any(), any())).thenAnswer(
        (_) async => settingsWire(
          preset: 'openai',
          baseUrl: 'https://api.openai.com/v1',
          apiKeySet: true,
          remote: true,
        ),
      );

      expect(
        await repository.load(),
        const Right(
          ProviderSettings(
            preset: ProviderPreset.openai,
            baseUrl: 'https://api.openai.com/v1',
            apiKeySet: true,
          ),
        ),
      );
    });

    test('a sidecar error arrives as a Failure', () async {
      when(() => sidecar.send(any(), any()))
          .thenThrow(const SidecarException(503, 'the sidecar is not ready'));

      expect(
        await repository.load(),
        const Left(
          ServerFailure(status: 503, message: 'the sidecar is not ready'),
        ),
      );
    });
  });

  group('save', () {
    setUp(
      () =>
          when(() => sidecar.send(any(), any(), any()))
              .thenAnswer((_) async => settingsWire()),
    );

    test('stores the settings under the names the sidecar uses', () async {
      await repository.save(
        const ProviderSettings(
          preset: ProviderPreset.openRouter,
          baseUrl: '  https://openrouter.ai/api/v1  ',
          analysisModel: 'gpt-4o',
          chatModel: 'gpt-4o-mini',
        ),
      );

      verify(
        () => sidecar.send('PUT', '/settings', {
          'preset': 'openrouter',
          'base_url': 'https://openrouter.ai/api/v1',
          'analysis_model': 'gpt-4o',
          'chat_model': 'gpt-4o-mini',
        }),
      ).called(1);
    });

    test(
      'an empty key would clear the keychain, so no field is sent',
      () async {
        await repository.save(
          const ProviderSettings(baseUrl: 'http://localhost:11434/v1'),
          apiKey: '',
        );

        verify(
          () => sidecar.send('PUT', '/settings', {
            'preset': 'ollama',
            'base_url': 'http://localhost:11434/v1',
            'analysis_model': '',
            'chat_model': '',
          }),
        ).called(1);
      },
    );

    test('a key that was typed is sent once', () async {
      await repository.save(
        const ProviderSettings(baseUrl: 'https://api.openai.com/v1'),
        apiKey: 'sk-123',
      );

      final body =
          verify(() => sidecar.send('PUT', '/settings', captureAny()))
                  .captured
                  .single
              as Map<String, dynamic>;
      expect(body['api_key'], 'sk-123');
    });

    test('answers what the sidecar now holds', () async {
      when(() => sidecar.send(any(), any(), any())).thenAnswer(
        (_) async => settingsWire(analysisModel: 'llama3.1', apiKeySet: true),
      );

      expect(
        await repository.save(const ProviderSettings(baseUrl: 'x')),
        const Right(
          ProviderSettings(
            baseUrl: 'http://localhost:11434/v1',
            analysisModel: 'llama3.1',
            apiKeySet: true,
          ),
        ),
      );
    });
  });

  group('test', () {
    test('asks for the models with no model named', () async {
      when(() => sidecar.send(any(), any(), any())).thenAnswer(
        (_) async => {
          'ok': true,
          'models': <String>['a', 'b'],
        },
      );

      expect(
        await repository.test(baseUrl: '  http://localhost:11434/v1  '),
        const Right(ConnectionTest(ok: true, models: ['a', 'b'])),
      );
      verify(
        () => sidecar.send('POST', '/llm/test', {
          'base_url': 'http://localhost:11434/v1',
          'model': '',
        }),
      ).called(1);
    });

    test('names the model and the key when both were given', () async {
      when(() => sidecar.send(any(), any(), any()))
          .thenAnswer((_) async => {'ok': true, 'mode': 'json_schema'});

      expect(
        await repository.test(
          baseUrl: 'https://api.openai.com/v1',
          apiKey: 'sk-123',
          model: 'gpt-4o',
        ),
        const Right(ConnectionTest(ok: true, mode: 'json_schema')),
      );
      verify(
        () => sidecar.send('POST', '/llm/test', {
          'base_url': 'https://api.openai.com/v1',
          'api_key': 'sk-123',
          'model': 'gpt-4o',
        }),
      ).called(1);
    });

    test('a server that would not answer is a result, not a failure', () async {
      when(() => sidecar.send(any(), any(), any())).thenAnswer(
        (_) async => {
          'ok': false,
          'error': "Can't reach the server",
          'hint': 'ollama pull qwen3:8b',
        },
      );

      expect(
        await repository.test(baseUrl: 'http://127.0.0.1:9/v1'),
        const Right(
          ConnectionTest(
            ok: false,
            hint: 'ollama pull qwen3:8b',
            error: "Can't reach the server",
          ),
        ),
      );
    });

    test('a sidecar that would not answer at all is a failure', () async {
      when(() => sidecar.send(any(), any(), any()))
          .thenThrow(const SidecarException(500, 'Internal Server Error'));

      expect(
        await repository.test(baseUrl: 'http://localhost:11434/v1'),
        const Left(
          ServerFailure(status: 500, message: 'Internal Server Error'),
        ),
      );
    });
  });
}
