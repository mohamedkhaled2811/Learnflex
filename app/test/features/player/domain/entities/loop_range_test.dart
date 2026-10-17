import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';

void main() {
  const at10 = Duration(seconds: 10);
  const at30 = Duration(seconds: 30);

  test('pressing next walks A, then B, then clears', () {
    final a = LoopRange.none.keyNext(at10);
    expect((a.a, a.b), (at10, null));

    final ab = a.keyNext(at30);
    expect((ab.a, ab.b), (at10, at30));

    expect(ab.keyNext(at30), LoopRange.none);
  });

  test('a second mark before the first is the same loop, in time order', () {
    final loop = const LoopRange(a: at30).keyNext(at10);
    expect((loop.a, loop.b), (at10, at30));
  });

  test('the span needs both ends', () {
    expect(const LoopRange(a: at10).span, isNull);
    expect(const LoopRange(a: at10, b: at30).span, (at10, at30));
    expect(LoopRange.none.isSet, isFalse);
    expect(const LoopRange(a: at10).isSet, isTrue);
  });
}
