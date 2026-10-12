import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/llm_tracing/domain/llm_tracing_repository.dart';
import 'package:learnflex/features/llm_tracing/presentation/bloc/llm_tracing_bloc.dart';
import 'package:learnflex/features/llm_tracing/presentation/widgets/llm_tracing_settings_tile.dart';

class FakeLlmTracingRepository implements LlmTracingRepository {
  LlmTraceSettings settings = const LlmTraceSettings(
    enabled: false,
    logFilePath: r'C:\Users\Me\AppData\logs\llm-trace.log',
  );
  Object? updateError;

  @override
  Future<LlmTraceSettings> load() async => settings;

  @override
  Future<LlmTraceSettings> setEnabled(bool enabled) async {
    if (updateError case final error?) throw error;
    settings = LlmTraceSettings(
      enabled: enabled,
      logFilePath: settings.logFilePath,
    );
    return settings;
  }
}

void main() {
  late FakeLlmTracingRepository repository;
  late LlmTracingBloc bloc;

  setUp(() {
    repository = FakeLlmTracingRepository();
    bloc = LlmTracingBloc(repository);
  });

  tearDown(() async => bloc.close());

  Widget buildSubject() {
    bloc.add(const LlmTracingLoadRequested());
    return MaterialApp(
      home: Scaffold(
        body: BlocProvider.value(
          value: bloc,
          child: const LlmTracingSettingsTile(),
        ),
      ),
    );
  }

  Future<void> pumpUntilReady(WidgetTester tester) async {
    await tester.pump();
    if (bloc.state.status != LlmTracingStatus.ready) {
      await tester.runAsync(
        () => bloc.stream
            .firstWhere((state) => state.status == LlmTracingStatus.ready)
            .timeout(const Duration(seconds: 2)),
      );
    }
    await tester.pump();
    expect(bloc.state.status, LlmTracingStatus.ready);
  }

  testWidgets('sits inside a coloured DecoratedBox without a Material warning', (
    tester,
  ) async {
    // The settings screen puts this tile in GlassPanel, whose DecoratedBox paints the background.
    // ListTile warns when the nearest Material is above such a box, so the tile must bring its own.
    bloc.add(const LlmTracingLoadRequested());
    await tester.pumpWidget(
      MaterialApp(
        home: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0x9E161820)),
          child: BlocProvider.value(
            value: bloc,
            child: const LlmTracingSettingsTile(),
          ),
        ),
      ),
    );
    await pumpUntilReady(tester);

    expect(tester.takeException(), isNull);
  });

  testWidgets('shows the disabled setting without the trace path', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());
    await pumpUntilReady(tester);

    expect(find.text('LLM request tracing'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    expect(find.textContaining('llm-trace.log'), findsNothing);
  });

  testWidgets('enabling tracing shows the saved local log path', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());
    await pumpUntilReady(tester);

    await tester.tap(find.byType(Switch));
    await pumpUntilReady(tester);

    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );
    expect(
      find.textContaining('Exact prompts, model responses'),
      findsOneWidget,
    );
    expect(
      find.textContaining(r'C:\Users\Me\AppData\logs\llm-trace.log'),
      findsOneWidget,
    );
  });

  testWidgets('disabling tracing hides the local log path', (tester) async {
    repository.settings = LlmTraceSettings(
      enabled: true,
      logFilePath: repository.settings.logFilePath,
    );
    await tester.pumpWidget(buildSubject());
    await pumpUntilReady(tester);

    expect(find.textContaining('llm-trace.log'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await pumpUntilReady(tester);

    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    expect(find.textContaining('llm-trace.log'), findsNothing);
  });

  testWidgets('reports save failure and keeps the persisted value', (
    tester,
  ) async {
    repository.updateError = Exception('Sidecar unavailable');
    await tester.pumpWidget(buildSubject());
    await pumpUntilReady(tester);

    await tester.tap(find.byType(Switch));
    await pumpUntilReady(tester);

    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    expect(find.textContaining('Sidecar unavailable'), findsOneWidget);
  });
}
