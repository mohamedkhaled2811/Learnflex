import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/connection_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/load_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/save_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/test_connection.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_state.dart';
import 'package:mocktail/mocktail.dart';

class FakeSettings extends Mock implements SettingsRepository {}

const saved = ProviderSettings(
  preset: ProviderPreset.lmStudio,
  baseUrl: 'http://localhost:1234/v1',
  analysisModel: 'qwen3',
  chatModel: '',
  apiKeySet: true,
);

void main() {
  late FakeSettings settings;
  late ProviderSettingsCubit cubit;

  setUpAll(() => registerFallbackValue(const ProviderSettings(baseUrl: '')));

  setUp(() {
    settings = FakeSettings();
    cubit = ProviderSettingsCubit(
      LoadProviderSettings(settings),
      SaveProviderSettings(settings),
      TestConnection(settings),
    );
    when(() => settings.load()).thenAnswer((_) async => const Right(saved));
    when(
      () => settings.test(
        baseUrl: any(named: 'baseUrl'),
        apiKey: any(named: 'apiKey'),
        model: any(named: 'model'),
      ),
    ).thenAnswer(
      (_) async => const Right(ConnectionTest(ok: true, models: ['qwen3'])),
    );
    when(() => settings.save(any(), apiKey: any(named: 'apiKey')))
        .thenAnswer((_) async => const Right(saved));
  });

  tearDown(() => cubit.close());

  group('open', () {
    test(
      'fills the state from what was stored, then lists the models',
      () async {
        await cubit.open();

        expect(cubit.state.preset, ProviderPreset.lmStudio);
        expect(cubit.state.baseUrl, 'http://localhost:1234/v1');
        expect(cubit.state.analysisModel, 'qwen3');
        expect(cubit.state.apiKeySet, isTrue);
        expect(cubit.state.models, ['qwen3']);
        expect(cubit.state.busy, isFalse);
        verify(
          () => settings.test(
            baseUrl: 'http://localhost:1234/v1',
            apiKey: '',
            model: '',
          ),
        ).called(1);
      },
    );

    test('a load that fails still clears the busy, and says why', () async {
      when(() => settings.load()).thenAnswer(
        (_) async => const Left(ServerFailure(status: 503, message: 'down')),
      );

      await cubit.open();

      expect(cubit.state.busy, isFalse);
      expect(cubit.state.status, const ProviderTestFailed('down'));
      expect(cubit.state.failed, isTrue);
      // Nothing is stored to test, so no server is asked.
      verifyNever(
        () => settings.test(
          baseUrl: any(named: 'baseUrl'),
          apiKey: any(named: 'apiKey'),
          model: any(named: 'model'),
        ),
      );
    });
  });

  group('the state', () {
    test(
      'says whether the base URL is on another machine, and names it',
      () async {
        await cubit.open();

        expect(cubit.state.remote, isFalse);
        expect(cubit.state.remoteHost, 'localhost');

        cubit.baseUrlChanged('https://api.openai.com/v1');

        expect(cubit.state.remote, isTrue);
        expect(cubit.state.remoteHost, 'api.openai.com');
      },
    );
  });

  group('selectPreset', () {
    test('a preset with an address fills the base URL in', () async {
      await cubit.open();

      cubit.selectPreset(ProviderPreset.openai);

      expect(cubit.state.preset, ProviderPreset.openai);
      expect(cubit.state.baseUrl, 'https://api.openai.com/v1');
    });

    test('a preset with no address leaves the base URL alone', () async {
      await cubit.open();

      cubit.selectPreset(ProviderPreset.custom);

      expect(cubit.state.preset, ProviderPreset.custom);
      expect(cubit.state.baseUrl, 'http://localhost:1234/v1');
    });

    test('model names belong to a server, so both go', () async {
      await cubit.open();

      cubit.selectPreset(ProviderPreset.ollama);

      expect(cubit.state.analysisModel, isEmpty);
      expect(cubit.state.chatModel, isEmpty);
      expect(cubit.state.models, isEmpty);
      expect(cubit.state.status, isNull);
    });
  });

  group('baseUrlChanged', () {
    test('an address that was typed is a custom server', () async {
      await cubit.open();

      cubit.baseUrlChanged('https://192.168.1.10:11434/v1');

      expect(cubit.state.preset, ProviderPreset.custom);
      expect(cubit.state.baseUrl, 'https://192.168.1.10:11434/v1');
    });
  });

  group('testConnection', () {
    test('is busy while it runs and not after', () async {
      final done = cubit.testConnection();

      expect(cubit.state.busy, isTrue);
      expect(cubit.state.status, const ProviderTesting());

      await done;

      expect(cubit.state.busy, isFalse);
      expect(
        cubit.state.status,
        const ProviderTested(ConnectionTest(ok: true, models: ['qwen3']), ''),
      );
    });

    test('a model named is checked and named in the status', () async {
      await cubit.testConnection(model: 'qwen3');

      expect(
        cubit.state.status,
        const ProviderTested(
          ConnectionTest(ok: true, models: ['qwen3']),
          'qwen3',
        ),
      );
    });

    test(
      'a server that refused is a result, and not a failure of the request',
      () async {
        when(
          () => settings.test(
            baseUrl: any(named: 'baseUrl'),
            apiKey: any(named: 'apiKey'),
            model: any(named: 'model'),
          ),
        ).thenAnswer(
          (_) async => const Right(
            ConnectionTest(ok: false, hint: 'ollama pull qwen3', error: 'no'),
          ),
        );

        expect(await cubit.testConnection(), isFalse);

        expect(
          cubit.state.status,
          const ProviderTested(
            ConnectionTest(ok: false, hint: 'ollama pull qwen3', error: 'no'),
            '',
          ),
        );
        expect(cubit.state.hint, 'ollama pull qwen3');
        expect(cubit.state.failed, isTrue);
      },
    );

    test('a request that could not be made is a failure', () async {
      when(
        () => settings.test(
          baseUrl: any(named: 'baseUrl'),
          apiKey: any(named: 'apiKey'),
          model: any(named: 'model'),
        ),
      ).thenAnswer(
        (_) async => const Left(ServerFailure(status: 500, message: 'boom')),
      );

      expect(await cubit.testConnection(), isFalse);

      expect(cubit.state.status, const ProviderTestFailed('boom'));
      expect(cubit.state.busy, isFalse);
    });

    test('the model list stays on screen while a new test runs', () async {
      await cubit.testConnection();
      final listed = cubit.state.models;

      cubit.testConnection(model: 'qwen3');

      expect(cubit.state.models, listed);
    });
  });

  group('save', () {
    test('stores the state, then checks each chosen model once', () async {
      await cubit.open();
      cubit.chatModelChanged('qwen3');
      clearInteractions(settings);

      expect(await cubit.save(), isTrue);

      verify(
        () => settings.save(
          const ProviderSettings(
            preset: ProviderPreset.lmStudio,
            baseUrl: 'http://localhost:1234/v1',
            analysisModel: 'qwen3',
            chatModel: 'qwen3',
            apiKeySet: true,
          ),
          apiKey: '',
        ),
      ).called(1);
      // Both models are the same name, so it is checked once.
      verify(
        () => settings.test(
          baseUrl: 'http://localhost:1234/v1',
          apiKey: '',
          model: 'qwen3',
        ),
      ).called(1);
    });

    test('an empty chat model is not checked of its own', () async {
      await cubit.open();
      cubit.analysisModelChanged('');
      clearInteractions(settings);

      expect(await cubit.save(), isTrue);

      verifyNever(
        () => settings.test(
          baseUrl: any(named: 'baseUrl'),
          apiKey: any(named: 'apiKey'),
          model: any(named: 'model'),
        ),
      );
    });

    test(
      'a model that will not work leaves the failing state standing',
      () async {
        await cubit.open();
        when(
          () => settings.test(
            baseUrl: any(named: 'baseUrl'),
            apiKey: any(named: 'apiKey'),
            model: any(named: 'model'),
          ),
        ).thenAnswer(
          (_) async => const Right(
            ConnectionTest(ok: false, error: 'no JSON mode for this one'),
          ),
        );

        expect(await cubit.save(), isFalse);

        expect(cubit.state.failed, isTrue);
        expect(
          cubit.state.status,
          const ProviderTested(
            ConnectionTest(ok: false, error: 'no JSON mode for this one'),
            'qwen3',
          ),
        );
      },
    );

    test('a store that fails says so and does not close the dialog', () async {
      await cubit.open();
      when(() => settings.save(any(), apiKey: any(named: 'apiKey'))).thenAnswer(
        (_) async => const Left(ServerFailure(status: 500, message: 'nope')),
      );

      expect(await cubit.save(), isFalse);

      expect(cubit.state.status, const ProviderTestFailed('nope'));
      expect(cubit.state.busy, isFalse);
    });

    test('a key that was typed is stored, and the field is cleared', () async {
      await cubit.open();
      cubit.apiKeyChanged('sk-123');

      await cubit.save();

      verify(() => settings.save(any(), apiKey: 'sk-123')).called(1);
      expect(cubit.state.apiKey, isEmpty);
    });

    test('what the sidecar holds for the key comes back', () async {
      await cubit.open();
      when(() => settings.save(any(), apiKey: any(named: 'apiKey'))).thenAnswer(
        (_) async =>
            const Right(ProviderSettings(baseUrl: 'x', apiKeySet: true)),
      );

      await cubit.save();

      expect(cubit.state.apiKeySet, isTrue);
    });
  });
}
