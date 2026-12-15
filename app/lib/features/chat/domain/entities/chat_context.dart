import 'package:equatable/equatable.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';

/// The lines a question is answered from, assembled at ask time around the
/// line on screen at [position].
///
/// The anchor is the last cue that started by [position] — the line being
/// shown, or, in a gap between lines, the last one heard. Before the first
/// cue it is that first cue. Around the anchor the window holds the lines
/// that started in the [precedingWindow] before it, up to
/// [maxPrecedingCues] of them, and the lines starting in the
/// [followingWindow] after it, up to [maxFollowingCues] — the exchange the
/// anchor sits in, on both sides. The whole window is bounded by
/// [maxCharacters] as it will be written out, timestamp and line break
/// included; lines furthest from the anchor go first, and the anchor itself
/// is always kept. With no cues the context is empty.
class ChatContext extends Equatable {
  const ChatContext({this.cues = const [], this.anchor});

  /// Comes in: the loaded cues and where playback is in them, in cue time.
  /// Out: the window described above, in cue order.
  factory ChatContext.at({
    required List<Cue> cues,
    required Duration position,
  }) {
    if (cues.isEmpty) return const ChatContext();
    var anchorAt = lastStarted(cues, position);
    if (anchorAt < 0) anchorAt = 0;
    final anchor = cues[anchorAt];

    final window = <Cue>[];
    var preceding = 0;
    for (var i = anchorAt; i >= 0; i--) {
      if (cues[i].start < anchor.start - precedingWindow) break;
      if (i != anchorAt) {
        if (preceding >= maxPrecedingCues) break;
        preceding++;
      }
      window.insert(0, cues[i]);
    }
    var following = 0;
    for (var i = anchorAt + 1; i < cues.length; i++) {
      if (cues[i].start > anchor.start + followingWindow) break;
      if (following >= maxFollowingCues) break;
      following++;
      window.add(cues[i]);
    }

    final context = ChatContext(cues: window, anchor: anchor);
    return context._bounded();
  }

  /// Lines that started within this long before the anchor are context.
  static const precedingWindow = Duration(seconds: 90);

  /// Lines starting within this long after the anchor are context.
  static const followingWindow = Duration(seconds: 15);

  /// How many lines before the anchor the window may hold.
  static const maxPrecedingCues = 25;

  /// How many lines after the anchor the window may hold.
  static const maxFollowingCues = 3;

  /// The window as written out — a timestamped line per cue — is at most
  /// this many characters: about 1500 tokens at four characters a token.
  static const maxCharacters = 6000;

  /// What a written-out line carries besides its text: `[00:00] ` and its
  /// line break, with room to spare.
  static const _lineOverheadCharacters = 16;

  final List<Cue> cues;

  /// The line the window is built around; null when there are no cues.
  final Cue? anchor;

  bool get isEmpty => cues.isEmpty;

  /// The window's length as it will be written out, overhead included.
  int get estimatedCharacters => cues.fold(
    0,
    (total, cue) =>
        total + cue.text.replaceAll('\n', ' ').length + _lineOverheadCharacters,
  );

  ChatContext _bounded() {
    final kept = [...cues];
    while (kept.length > 1 && _lengthOf(kept) > maxCharacters) {
      final anchorAt = kept.indexWhere((cue) => identical(cue, anchor));
      var farthest = 0;
      var farthestDistance = -1;
      for (var i = 0; i < kept.length; i++) {
        if (i == anchorAt) continue;
        final distance = (i - anchorAt).abs();
        if (distance > farthestDistance) {
          farthestDistance = distance;
          farthest = i;
        }
      }
      kept.removeAt(farthest);
    }
    return ChatContext(cues: kept, anchor: anchor);
  }

  static int _lengthOf(List<Cue> cues) => cues.fold(
    0,
    (total, cue) =>
        total + cue.text.replaceAll('\n', ' ').length + _lineOverheadCharacters,
  );

  @override
  List<Object?> get props => [cues, anchor];
}
