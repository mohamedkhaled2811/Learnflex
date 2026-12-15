import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/chat/domain/entities/chat_context.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// One line every 2 s; each text names its own index so leaks are easy to spot.
List<Cue> lineEveryTwoSeconds(int count, {int textLength = 0}) => [
  for (var i = 0; i < count; i++)
    Cue(
      i,
      Duration(seconds: i * 2),
      Duration(seconds: i * 2) + const Duration(milliseconds: 1500),
      textLength > 0 ? 'line $i ${'x' * textLength}' : 'line $i says something',
    ),
];

List<int> indicesOf(ChatContext context) => [
  for (final cue in context.cues) cue.index,
];

void main() {
  group('the window around the line on screen', () {
    test('contains the current cue and the policy window around it', () {
      final context = ChatContext.at(
        cues: lineEveryTwoSeconds(300),
        position: const Duration(seconds: 100),
      );

      // Anchor is cue 50 (starts at 100 s): 25 preceding cues back to cue 25
      // (the 90 s window would reach cue 5, the count bound comes first) and
      // the following cues 51..53.
      expect(indicesOf(context), [for (var i = 25; i <= 53; i++) i]);
      expect(context.anchor?.index, 50);
    });

    test('advancing playback re-anchors the window at the new line', () {
      final cues = lineEveryTwoSeconds(300);

      final first = ChatContext.at(
        cues: cues,
        position: const Duration(seconds: 100),
      );
      final second = ChatContext.at(
        cues: cues,
        position: const Duration(seconds: 200),
      );

      expect(first.anchor?.index, 50);
      expect(second.anchor?.index, 100);
      expect(indicesOf(second), [for (var i = 75; i <= 103; i++) i]);
    });

    test('asking exactly when a cue starts anchors on that cue', () {
      final context = ChatContext.at(
        cues: lineEveryTwoSeconds(300),
        position: const Duration(seconds: 100),
      );

      expect(context.cues, contains(predicate<Cue>((cue) => cue.index == 50)));
    });

    test('in the gap after a line, the anchor is the last line heard', () {
      // Cue 50 runs 100.0-101.5 s; at 101.8 s nothing is on screen.
      final context = ChatContext.at(
        cues: lineEveryTwoSeconds(300),
        position: const Duration(milliseconds: 101800),
      );

      expect(context.anchor?.index, 50);
    });

    test('seeking back while paused re-anchors on the seek target', () {
      final cues = lineEveryTwoSeconds(300);
      ChatContext.at(cues: cues, position: const Duration(seconds: 200));

      final afterSeekBack = ChatContext.at(
        cues: cues,
        position: const Duration(seconds: 20),
      );

      expect(afterSeekBack.anchor?.index, 10);
      expect(indicesOf(afterSeekBack), [for (var i = 0; i <= 13; i++) i]);
    });
  });

  group('the edges of the film', () {
    test('at the first cue there is nothing before it', () {
      final context = ChatContext.at(
        cues: lineEveryTwoSeconds(300),
        position: Duration.zero,
      );

      expect(context.anchor?.index, 0);
      expect(indicesOf(context), [0, 1, 2, 3]);
    });

    test('before the first cue, the first cue is the anchor', () {
      final cues = [
        for (var i = 0; i < 10; i++)
          Cue(
            i,
            Duration(seconds: 60 + i * 2),
            Duration(seconds: 60 + i * 2) + const Duration(seconds: 1),
            'line $i',
          ),
      ];

      final context = ChatContext.at(cues: cues, position: Duration.zero);

      expect(context.anchor?.index, 0);
      expect(indicesOf(context), [0, 1, 2, 3]);
    });

    test('at the last cue there is nothing after it', () {
      final context = ChatContext.at(
        cues: lineEveryTwoSeconds(10),
        position: const Duration(seconds: 18),
      );

      expect(context.anchor?.index, 9);
      expect(indicesOf(context), [for (var i = 0; i <= 9; i++) i]);
    });

    test('with no subtitle loaded the context is empty', () {
      final context = ChatContext.at(
        cues: const [],
        position: const Duration(seconds: 30),
      );

      expect(context.cues, isEmpty);
      expect(context.anchor, isNull);
      expect(context.isEmpty, isTrue);
    });
  });

  group('the bounds hold at every position', () {
    test('anchor always present, window bounded, cost bounded', () {
      final cues = lineEveryTwoSeconds(300);

      for (var ms = 0; ms <= 600000; ms += 777) {
        final position = Duration(milliseconds: ms);
        final context = ChatContext.at(cues: cues, position: position);
        final anchorIndex = context.anchor!.index;
        final anchor = cues[anchorIndex];

        expect(
          indicesOf(context),
          contains(anchorIndex),
          reason: 'anchor missing at $ms ms',
        );
        expect(
          context.cues.length,
          lessThanOrEqualTo(
            ChatContext.maxPrecedingCues + 1 + ChatContext.maxFollowingCues,
          ),
          reason: 'too many cues at $ms ms',
        );
        for (final cue in context.cues) {
          expect(
            cue.start,
            greaterThanOrEqualTo(anchor.start - ChatContext.precedingWindow),
            reason: 'cue ${cue.index} too far before anchor at $ms ms',
          );
          expect(
            cue.start,
            lessThanOrEqualTo(anchor.start + ChatContext.followingWindow),
            reason: 'cue ${cue.index} too far after anchor at $ms ms',
          );
        }
        expect(
          context.estimatedCharacters,
          lessThanOrEqualTo(ChatContext.maxCharacters),
          reason: 'context over budget at $ms ms',
        );
        final sorted = [...indicesOf(context)]..sort();
        expect(indicesOf(context), sorted, reason: 'unordered at $ms ms');
      }
    });

    test('over budget, the lines nearest the anchor are kept', () {
      final context = ChatContext.at(
        cues: lineEveryTwoSeconds(300, textLength: 500),
        position: const Duration(seconds: 100),
      );

      expect(
        context.estimatedCharacters,
        lessThanOrEqualTo(ChatContext.maxCharacters),
      );
      expect(context.cues, contains(predicate<Cue>((cue) => cue.index == 50)));
      expect(context.cues, contains(predicate<Cue>((cue) => cue.index == 49)));
      expect(context.cues, contains(predicate<Cue>((cue) => cue.index == 51)));
    });
  });
}
