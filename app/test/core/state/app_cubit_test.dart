import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/state/app_cubit.dart';

/// A cubit that emits on request, for the closed-cubit behavior.
class _Counter extends AppCubit<int> {
  _Counter() : super(0);

  void bump() => emit(state + 1);
}

void main() {
  test('emits while it is open', () async {
    final cubit = _Counter();
    final seen = <int>[];
    final sub = cubit.stream.listen(seen.add);

    cubit.bump();
    cubit.bump();
    await pumpEventQueue();

    expect(cubit.state, 2);
    expect(seen, [1, 2]);
    await sub.cancel();
    await cubit.close();
  });

  test('drops emissions after it is closed instead of throwing', () async {
    final cubit = _Counter();
    cubit.bump();
    await cubit.close();

    expect(() => cubit.bump(), returnsNormally);
    expect(cubit.state, 1);
  });
}
