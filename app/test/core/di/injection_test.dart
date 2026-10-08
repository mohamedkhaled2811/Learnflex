import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:learnflex/core/di/injection.dart';

void main() {
  setUp(configureDependencies);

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
}
