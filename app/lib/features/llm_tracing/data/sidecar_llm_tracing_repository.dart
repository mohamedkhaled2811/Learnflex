import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/llm_tracing/domain/llm_tracing_repository.dart';

class SidecarLlmTracingRepository implements LlmTracingRepository {
  const SidecarLlmTracingRepository(this._sidecar);

  final SidecarClient _sidecar;

  @override
  Future<LlmTraceSettings> load() async => _parse(
    await _sidecar.send('GET', '/settings'),
  );

  @override
  Future<LlmTraceSettings> setEnabled(bool enabled) async => _parse(
    await _sidecar.send('PUT', '/settings', {'llm_trace_enabled': enabled}),
  );

  LlmTraceSettings _parse(Map<String, dynamic> response) {
    final enabled = response['llm_trace_enabled'];
    final path = response['llm_trace_log_path'];
    if (enabled is! bool || (path != null && path is! String)) {
      throw const FormatException('Invalid LLM tracing settings from sidecar');
    }
    return LlmTraceSettings(enabled: enabled, logFilePath: path as String?);
  }
}
