import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

void main() {
  final cues = [
    Cue(0, s(1), s(3), 'one'),
    Cue(1, s(2), s(6), 'two (overlaps one)'),
    Cue(2, s(7), s(8), 'three'),
  ];

  test('lastStarted finds the latest cue that has begun', () {
    expect(lastStarted(cues, s(0.5)), -1);
    expect(lastStarted(cues, s(1)), 0);
    expect(lastStarted(cues, s(6.5)), 1);
    expect(lastStarted(cues, s(99)), 2);
  });

  test('activeAt returns every cue on screen, in order, end exclusive', () {
    expect(activeAt(cues, s(2.5)).map((c) => c.index), [0, 1]);
    expect(activeAt(cues, s(3)).map((c) => c.index), [1]);
    expect(activeAt(cues, s(6.5)), isEmpty);
    expect(activeAt([], s(1)), isEmpty);
  });

  test('a cue starting where the last one ends is the only one showing', () {
    final abutting = [
      Cue(0, s(1), s(3), 'one'),
      Cue(1, s(3), s(5), 'two'),
    ];
    expect(activeAt(abutting, s(2.5)).map((c) => c.index), [0]);
    expect(activeAt(abutting, s(3)).map((c) => c.index), [1]);
  });

  test('fromJson reads the sidecar keys into durations', () {
    final cue = Cue.fromJson({
      'index': 4,
      'start_ms': 1500,
      'end_ms': 2750,
      'text': 'a line',
    });
    expect(cue.index, 4);
    expect(cue.start, const Duration(milliseconds: 1500));
    expect(cue.end, const Duration(milliseconds: 2750));
    expect(cue.text, 'a line');
  });
}
