import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/domain/entities/marker.dart';

Marker m(
  int seconds,
  String term, {
  bool expression = false,
  bool saved = false,
}) => (
  at: Duration(seconds: seconds),
  term: term,
  expression: expression,
  saved: saved,
);

void main() {
  // 100 s over 100 px: one second per pixel.
  const total = Duration(seconds: 100);

  test('markers closer than 8 px merge, with every word listed once', () {
    final c = clusterMarkers(
      [m(50, 'b'), m(10, 'a'), m(12, 'c'), m(17, 'a'), m(18, 'd')],
      total,
      100,
    );
    expect([for (final x in c) x.markers.length], [3, 1, 1]);
    expect(c[0].terms, ['a', 'c']);
    expect(c[0].x, closeTo(13, 1e-9)); // mean of 10, 12, 17
    expect(c[0].first, const Duration(seconds: 10));
    expect(c[1].terms, ['d']); // 18 is 8 px from 10: a new group
  });

  test('a group is an expression only when all its markers are', () {
    final c = clusterMarkers(
      [m(1, 'x', expression: true), m(2, 'y'), m(60, 'z', expression: true)],
      total,
      100,
    );
    expect([for (final x in c) x.expression], [false, true]);
  });

  test('a group is saved when any of its markers is', () {
    final c = clusterMarkers(
      [m(1, 'x', expression: true, saved: true), m(2, 'y'), m(60, 'z')],
      total,
      100,
    );
    expect([for (final x in c) x.saved], [true, false]);
  });

  test('a wider timeline splits what a narrow one merges', () {
    final ms = [m(10, 'a'), m(14, 'b')];
    expect(clusterMarkers(ms, total, 100).length, 1);
    expect(clusterMarkers(ms, total, 400).length, 2);
    expect(clusterMarkers(ms, Duration.zero, 400), isEmpty);
  });
}
