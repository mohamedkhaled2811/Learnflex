import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/sidecar_launcher.dart';

/// Closes app-owned resources before resetting the dependency container.
Future<void> appShutdown() async {
  sl<SidecarClient>().close();
  await sl<SidecarLauncher>().stop();
  await resetDependencies();
}
