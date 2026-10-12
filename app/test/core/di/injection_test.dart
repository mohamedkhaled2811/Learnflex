import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:learnflex/core/di/core_di.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/llm_tracing/data/sidecar_llm_tracing_repository.dart';
import 'package:learnflex/features/llm_tracing/domain/llm_tracing_repository.dart';
import 'package:learnflex/features/llm_tracing/presentation/bloc/llm_tracing_bloc.dart';

void main() {
  tearDown(resetDependencies);

  test('sl is the shared GetIt instance', () {
    expect(sl, same(GetIt.instance));
  });

  test('resetDependencies empties the locator', () async {
    sl.registerSingleton<int>(1);

    expect(sl.isRegistered<int>(), isTrue);

    await resetDependencies();

    expect(sl.isRegistered<int>(), isFalse);
  });

  test('registers a shared repository and a Bloc factory', () async {
    final locator = GetIt.asNewInstance();
    final sidecar = SidecarClient(1, 'unused');
    locator.registerSingleton<SidecarClient>(sidecar);

    registerLlmTracingDependencies(locator);

    expect(locator<LlmTracingRepository>(), isA<SidecarLlmTracingRepository>());
    final firstBloc = locator<LlmTracingBloc>();
    final secondBloc = locator<LlmTracingBloc>();
    expect(firstBloc, isNot(same(secondBloc)));

    await firstBloc.close();
    await secondBloc.close();
    sidecar.close();
    await locator.reset();
  });
}
