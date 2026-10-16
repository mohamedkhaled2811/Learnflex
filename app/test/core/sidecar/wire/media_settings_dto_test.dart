import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/wire/media_settings_dto.dart';

void main() {
  group('the settings store', () {
    test('is the keys the app reads, under their wire names', () {
      final settings = MediaSettingsDto.fromJson(const {
        'preset': 'ollama',
        'base_url': 'http://localhost:11434/v1',
        'analysis_model': 'qwen2.5:7b',
        'chat_model': '',
        'api_key_set': true,
        'remote': false,
        'pause_on_unknown': true,
        'whisper_model': 'medium',
        'ui_language': 'ar',
      });

      expect(settings.preset, 'ollama');
      expect(settings.baseUrl, 'http://localhost:11434/v1');
      expect(settings.analysisModel, 'qwen2.5:7b');
      expect(settings.chatModel, isEmpty);
      expect(settings.apiKeySet, isTrue);
      expect(settings.remote, isFalse);
      expect(settings.pauseOnUnknown, isTrue);
      expect(settings.whisperModel, 'medium');
      expect(settings.uiLanguage, 'ar');
    });

    test('reads pause-on-unknown from a missing flag as off', () {
      final settings = MediaSettingsDto.fromJson(const {
        'preset': 'ollama',
        'base_url': 'http://localhost:11434/v1',
        'analysis_model': '',
        'chat_model': '',
        'api_key_set': false,
        'remote': false,
        'whisper_model': 'small',
        'ui_language': 'en',
      });

      expect(settings.pauseOnUnknown, isFalse);
    });

    test('a key the app cannot draw still fails rather than guesses', () {
      expect(
        () => MediaSettingsDto.fromJson(const {
          'preset': 'ollama',
          'base_url': 'http://localhost:11434/v1',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });
}
