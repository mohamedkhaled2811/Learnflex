import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/sidecar_launcher.dart';
import 'package:learnflex/features/llm_tracing/data/sidecar_llm_tracing_repository.dart';
import 'package:learnflex/features/llm_tracing/domain/llm_tracing_repository.dart';
import 'package:learnflex/features/llm_tracing/presentation/bloc/llm_tracing_bloc.dart';

void registerCoreDependencies(GetIt sl) {
  sl.registerSingletonAsync<SidecarLauncher>(SidecarLauncher.start);

  sl.registerSingletonWithDependencies<SidecarClient>(
    () => sl<SidecarLauncher>().client,
    dependsOn: [SidecarLauncher],
  );

  registerLlmTracingDependencies(sl);
}

void registerLlmTracingDependencies(GetIt sl) {
  sl.registerLazySingleton<LlmTracingRepository>(
    () => SidecarLlmTracingRepository(sl<SidecarClient>()),
  );
  sl.registerFactory<LlmTracingBloc>(
    () => LlmTracingBloc(sl<LlmTracingRepository>()),
  );
}
