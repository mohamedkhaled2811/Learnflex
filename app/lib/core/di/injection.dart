import 'package:get_it/get_it.dart';
import 'package:learnflex/core/di/core_di.dart';

final GetIt sl = GetIt.instance;

Future<void> configureDependencies() async {
  registerCoreDependencies(sl);
  await sl.allReady();
}

Future<void> resetDependencies() async {
  await sl.reset();
}
