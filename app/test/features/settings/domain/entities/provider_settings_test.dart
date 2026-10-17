import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';

void main() {
  group('a preset', () {
    test('fills in the address its server is at', () {
      expect(ProviderPreset.ollama.baseUrl, 'http://localhost:11434/v1');
      expect(ProviderPreset.lmStudio.baseUrl, 'http://localhost:1234/v1');
      expect(ProviderPreset.openai.baseUrl, 'https://api.openai.com/v1');
      expect(ProviderPreset.openRouter.baseUrl, 'https://openrouter.ai/api/v1');
      expect(ProviderPreset.custom.baseUrl, isNull);
    });

    test('stores under the name the sidecar uses', () {
      expect(ProviderPreset.ollama.wireName, 'ollama');
      expect(ProviderPreset.lmStudio.wireName, 'lmstudio');
      expect(ProviderPreset.openai.wireName, 'openai');
      expect(ProviderPreset.openRouter.wireName, 'openrouter');
      expect(ProviderPreset.custom.wireName, 'custom');
    });

    test('reads back from every name the sidecar stores', () {
      for (final preset in ProviderPreset.values) {
        expect(ProviderPreset.fromWire(preset.wireName), preset);
      }
    });

    test('a name the sidecar does not use is a custom one', () {
      expect(ProviderPreset.fromWire('nope'), ProviderPreset.custom);
      expect(ProviderPreset.fromWire(null), ProviderPreset.custom);
    });
  });

  group('isRemoteBaseUrl', () {
    test('is false for the hosts that are this machine', () {
      expect(isRemoteBaseUrl('http://localhost:11434/v1'), isFalse);
      expect(isRemoteBaseUrl('http://127.0.0.1:1234/v1'), isFalse);
      expect(isRemoteBaseUrl('http://[::1]:8000/v1'), isFalse);
      expect(isRemoteBaseUrl('http://0.0.0.0:1/v1'), isFalse);
    });

    test('is true for any other host', () {
      expect(isRemoteBaseUrl('https://api.openai.com/v1'), isTrue);
      expect(isRemoteBaseUrl('https://openrouter.ai/api/v1'), isTrue);
    });

    test('is true for an address that names no host', () {
      // Nothing is known about it, and the notice is the safer thing to show.
      expect(isRemoteBaseUrl(''), isTrue);
      expect(isRemoteBaseUrl('not a url'), isTrue);
    });
  });

  group('hostOf', () {
    test('is the host the address names', () {
      expect(hostOf('https://openrouter.ai/api/v1'), 'openrouter.ai');
      expect(hostOf('http://localhost:11434/v1'), 'localhost');
    });

    test('is empty for an address that names none', () {
      expect(hostOf(''), '');
      expect(hostOf('not a url'), '');
    });
  });

  group('ProviderSettings', () {
    test('answers Ollama on a machine with nothing chosen', () {
      const settings = ProviderSettings(baseUrl: '');
      expect(settings.preset, ProviderPreset.ollama);
      expect(settings.analysisModel, isEmpty);
      expect(settings.chatModel, isEmpty);
      expect(settings.apiKeySet, isFalse);
    });

    test('copyWith leaves every other field alone', () {
      const settings = ProviderSettings(
        preset: ProviderPreset.openai,
        baseUrl: 'https://api.openai.com/v1',
        analysisModel: 'gpt-4o',
        chatModel: 'gpt-4o-mini',
        apiKeySet: true,
      );

      expect(
        settings.copyWith(analysisModel: 'gpt-5'),
        const ProviderSettings(
          preset: ProviderPreset.openai,
          baseUrl: 'https://api.openai.com/v1',
          analysisModel: 'gpt-5',
          chatModel: 'gpt-4o-mini',
          apiKeySet: true,
        ),
      );
    });
  });
}
