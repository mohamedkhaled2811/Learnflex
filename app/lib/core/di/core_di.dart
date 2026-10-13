import 'package:get_it/get_it.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/sidecar_launcher.dart';
import 'package:learnflex/profile.dart';

void registerCoreDependencies(GetIt sl) {
  sl.registerSingletonAsync<SidecarLauncher>(SidecarLauncher.start);

  sl.registerSingletonWithDependencies<SidecarClient>(
    () => sl<SidecarLauncher>().client,
    dependsOn: [SidecarLauncher],
  );

  sl.registerSingletonAsync<Profiles>(() async {
    final profiles = Profiles(sl<SidecarClient>());
    await profiles.load();
    return profiles;
  }, dependsOn: [SidecarClient]);
}
