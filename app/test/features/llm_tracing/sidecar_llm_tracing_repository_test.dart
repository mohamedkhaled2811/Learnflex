import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/llm_tracing/data/sidecar_llm_tracing_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockSidecarClient extends Mock implements SidecarClient {}

void main() {
  late MockSidecarClient sidecar;
  late SidecarLlmTracingRepository repository;

  setUp(() {
    sidecar = MockSidecarClient();
    repository = SidecarLlmTracingRepository(sidecar);
  });

  test('loads the saved tracing state and local file path', () async {
    when(() => sidecar.send('GET', '/settings')).thenAnswer(
      (_) async => {
        'llm_trace_enabled': true,
        'llm_trace_log_path': r'C:\Users\Me\AppData\llm-trace.log',
      },
    );

    final settings = await repository.load();

    expect(settings.enabled, isTrue);
    expect(settings.logFilePath, r'C:\Users\Me\AppData\llm-trace.log');
    verify(() => sidecar.send('GET', '/settings')).called(1);
  });

  test('persists a tracing toggle and returns the applied state', () async {
    when(
      () => sidecar.send('PUT', '/settings', {'llm_trace_enabled': true}),
    ).thenAnswer(
      (_) async => {
        'llm_trace_enabled': true,
        'llm_trace_log_path': r'C:\logs\llm-trace.log',
      },
    );

    final settings = await repository.setEnabled(true);

    expect(settings.enabled, isTrue);
    expect(settings.logFilePath, r'C:\logs\llm-trace.log');
    verify(
      () => sidecar.send('PUT', '/settings', {'llm_trace_enabled': true}),
    ).called(1);
  });
}
