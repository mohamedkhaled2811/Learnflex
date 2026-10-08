import 'package:get_it/get_it.dart';

final GetIt sl = GetIt.instance;

Future<void> configureDependencies() async {
  // To-DO: Register app dependencies here
}

Future<void> resetDependencies() async {
  await sl.reset();
}
