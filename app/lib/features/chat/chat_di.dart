import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/chat/data/chat_api_repository.dart';
import 'package:learnflex/features/chat/domain/repositories/chat_repository.dart';
import 'package:learnflex/features/chat/domain/usecases/ask_question.dart';
import 'package:learnflex/features/chat/presentation/cubit/chat_cubit.dart';

/// Registers what the chat feature reads and writes. The cubit is registered
/// here and made at the tree edge, by whoever puts it above the panel — a cubit
/// belongs to a visit, not to the container.
void registerChatFeature(GetIt sl) {
  sl
    ..registerLazySingleton<ChatApiRepository>(
      () => ChatApiRepository(sl<SidecarClient>()),
    )
    ..registerLazySingleton<ChatRepository>(() => sl<ChatApiRepository>())
    ..registerLazySingleton<AskQuestion>(
      () => AskQuestion(sl<ChatRepository>()),
    )
    ..registerFactory(() => ChatCubit(sl<AskQuestion>()));
}
