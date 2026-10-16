import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/wire/llm_test_result_dto.dart';

void main() {
  group('what the server said to the settings test', () {
    test('is a list of models when it answered', () {
      final result = LlmTestResultDto.fromJson(const {
        'ok': true,
        'models': ['qwen2.5:7b', 'llama3.1:8b'],
        'mode': 'json_object',
      });

      expect(result.ok, isTrue);
      expect(result.models, ['qwen2.5:7b', 'llama3.1:8b']);
      expect(result.mode, 'json_object');
      expect(result.error, isNull);
    });

    test('has no models when the request itself failed, not a cast that throws', () {
      final result = LlmTestResultDto.fromJson(const {
        'ok': false,
        'error': 'connection refused',
      });

      expect(result.ok, isFalse);
      expect(result.models, isEmpty);
      expect(result.error, 'connection refused');
    });

    test('carries the hint when a model needs fetching', () {
      final result = LlmTestResultDto.fromJson(const {
        'ok': false,
        'models': ['qwen2.5:7b'],
        'hint': 'ollama pull qwen2.5:7b',
      });

      expect(result.ok, isFalse);
      expect(result.models, ['qwen2.5:7b']);
      expect(result.hint, 'ollama pull qwen2.5:7b');
    });

    test('leaves the mode unset when no model was named', () {
      final result = LlmTestResultDto.fromJson(const {'ok': true, 'models': <dynamic>[]});

      expect(result.mode, isNull);
      expect(result.models, isEmpty);
    });
  });
}
