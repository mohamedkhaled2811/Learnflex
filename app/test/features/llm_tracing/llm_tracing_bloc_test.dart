import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/llm_tracing/domain/llm_tracing_repository.dart';
import 'package:learnflex/features/llm_tracing/presentation/bloc/llm_tracing_bloc.dart';

class FakeLlmTracingRepository implements LlmTracingRepository {
  LlmTraceSettings settings = const LlmTraceSettings(
    enabled: false,
    logFilePath: r'C:\logs\llm-trace.log',
  );
  Object? loadError;
  Object? updateError;

  @override
  Future<LlmTraceSettings> load() async {
    if (loadError case final value?) throw value;
    return settings;
  }

  @override
  Future<LlmTraceSettings> setEnabled(bool enabled) async {
    if (updateError case final value?) throw value;
    settings = LlmTraceSettings(
      enabled: enabled,
      logFilePath: settings.logFilePath,
    );
    return settings;
  }
}

void main() {
  blocTest<LlmTracingBloc, LlmTracingState>(
    'loads the persisted trace state',
    build: () => LlmTracingBloc(
      FakeLlmTracingRepository()
        ..settings = const LlmTraceSettings(
          enabled: true,
          logFilePath: r'C:\logs\llm-trace.log',
        ),
    ),
    act: (bloc) => bloc.add(const LlmTracingLoadRequested()),
    expect: () => [
      const LlmTracingState(status: LlmTracingStatus.loading),
      const LlmTracingState(
        status: LlmTracingStatus.ready,
        enabled: true,
        logFilePath: r'C:\logs\llm-trace.log',
      ),
    ],
  );

  blocTest<LlmTracingBloc, LlmTracingState>(
    'shows a failed update without changing the saved setting',
    build: () {
      final repository = FakeLlmTracingRepository()
        ..updateError = StateError('sidecar unavailable');
      return LlmTracingBloc(repository);
    },
    act: (bloc) async {
      bloc.add(const LlmTracingLoadRequested());
      await bloc.stream.firstWhere(
        (state) => state.status == LlmTracingStatus.ready,
      );
      bloc.add(const LlmTracingEnabledChanged(true));
    },
    expect: () => [
      const LlmTracingState(status: LlmTracingStatus.loading),
      const LlmTracingState(
        status: LlmTracingStatus.ready,
        enabled: false,
        logFilePath: r'C:\logs\llm-trace.log',
      ),
      const LlmTracingState(
        status: LlmTracingStatus.saving,
        enabled: false,
        logFilePath: r'C:\logs\llm-trace.log',
      ),
      const LlmTracingState(
        status: LlmTracingStatus.ready,
        enabled: false,
        logFilePath: r'C:\logs\llm-trace.log',
        error: 'Bad state: sidecar unavailable',
      ),
    ],
  );
}
