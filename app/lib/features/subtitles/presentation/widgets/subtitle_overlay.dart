import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/blur_manager.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/core/utils/text_direction.dart';
import 'package:learnflex/features/player/domain/repositories/video_player_repository.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_token.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_cubit.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';
import 'package:learnflex/features/subtitles/presentation/widgets/subtitle_word.dart';

/// The subtitle line(s) on screen, drawn by the app so every word is clickable.
///
/// Which cues are on it comes from [SubtitlesState]; the position does not. The
/// layer below listens to the player's own position stream and rebuilds only
/// when the set of lines changes, so a position tick costs nothing.
class SubtitleOverlay extends StatelessWidget {
  const SubtitleOverlay({
    super.key,
    required this.player,
    required this.selected,
    required this.onWord,
    required this.onPhrase,
    required this.onSelecting,
  });

  final VideoPlayerRepository player;

  /// Words picked with shift+click.
  final Set<WordRef> selected;
  final void Function(Cue cue, String word, int line, int token) onWord;

  /// A drag across neighbouring words of one cue, over its line breaks too: the
  /// phrase as it is written, a line break read as a space.
  final void Function(Cue cue, String phrase) onPhrase;

  /// A drag has reached past the word it started on: a phrase is being picked.
  final VoidCallback onSelecting;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<SubtitlesCubit, SubtitlesState>(
    builder: (context, state) => _SubtitleLayer(
      player: player,
      cues: state.cues,
      native: state.showNative ? state.nativeCues : const [],
      // The second line is in the learner's own language, so that is what its
      // direction follows: a subtitle source is very often untagged.
      nativeRtl: Languages.isRtl(
        context.watch<ProfilesCubit>().state.active.nativeLang,
      ),
      offset: state.offset,
      blur: state.blur,
      selected: selected,
      onWord: onWord,
      onPhrase: onPhrase,
      onSelecting: onSelecting,
    ),
  );
}

class _SubtitleLayer extends StatefulWidget {
  const _SubtitleLayer({
    required this.player,
    required this.cues,
    required this.native,
    required this.nativeRtl,
    required this.offset,
    required this.blur,
    required this.selected,
    required this.onWord,
    required this.onPhrase,
    required this.onSelecting,
  });

  final VideoPlayerRepository player;
  final List<Cue> cues;

  /// The second line, in the learner's own language; empty when off or missing.
  final List<Cue> native;
  final bool nativeRtl;

  /// Shown at cue time + offset; the cue times themselves never change.
  final Duration offset;

  /// Listening practice: the text stays blurred until the pointer is over it.
  final bool blur;

  final Set<WordRef> selected;
  final void Function(Cue cue, String word, int line, int token) onWord;
  final void Function(Cue cue, String phrase) onPhrase;
  final VoidCallback onSelecting;

  @override
  State<_SubtitleLayer> createState() => _SubtitleLayerState();
}

class _SubtitleLayerState extends State<_SubtitleLayer> {
  late final StreamSubscription<Duration> ticks;
  List<Cue> shown = [];
  List<Cue> shownNative = [];
  bool hover = false;

  /// The word a press started on and the word the pointer is over now, each as
  /// (line, token) in one cue; null while no button is down.
  ({Cue cue, _Spot from, _Spot to})? drag;

  @override
  void initState() {
    super.initState();
    ticks = widget.player.position.listen(update);
    update(widget.player.positionNow);
  }

  @override
  void didUpdateWidget(_SubtitleLayer old) {
    super.didUpdateWidget(old);
    // A new cue list or a shifted offset takes effect at once, rather than
    // waiting for the next position tick.
    update(widget.player.positionNow);
  }

  @override
  void dispose() {
    ticks.cancel();
    super.dispose();
  }

  static bool _same(List<Cue> a, List<Cue> b) =>
      a.length == b.length &&
      Iterable.generate(a.length).every((i) => identical(a[i], b[i]));

  void update(Duration position) {
    if (!mounted) return;
    final t = position - widget.offset;
    final now = activeAt(widget.cues, t);
    final nat = activeAt(widget.native, t);
    if (!_same(now, shown) || !_same(nat, shownNative)) {
      setState(() {
        shown = now;
        shownNative = nat;
      });
    }
  }

  /// The drag's two ends, earlier first.
  static (_Spot, _Spot) _ends(_Spot a, _Spot b) =>
      _before(b, a) ? (b, a) : (a, b);

  static bool _before(_Spot a, _Spot b) =>
      a.line < b.line || (a.line == b.line && a.token < b.token);

  bool _dragged(Cue cue, int line, int token) {
    final d = drag;
    if (d == null || !identical(d.cue, cue)) return false;
    final (lo, hi) = _ends(d.from, d.to);
    final at = (line: line, token: token);
    return !_before(at, lo) && !_before(hi, at);
  }

  void _reach(Cue cue, int line, int token) {
    final d = drag;
    if (d == null || !identical(d.cue, cue)) return;
    final to = (line: line, token: token);
    if (d.from == d.to && to != d.from) widget.onSelecting();
    setState(() => drag = (cue: cue, from: d.from, to: to));
  }

  /// Letting go on the word the press started on is a click; anywhere else,
  /// the words between become one phrase, each line break read as a space.
  void _release() {
    final d = drag;
    if (d == null) return;
    setState(() => drag = null);
    final lines = d.cue.text.split('\n').map(tokenize).toList();
    final (lo, hi) = _ends(d.from, d.to);
    if (lo == hi) {
      widget.onWord(d.cue, lines[lo.line][lo.token].text, lo.line, lo.token);
      return;
    }
    widget.onPhrase(
      d.cue,
      [
        for (var l = lo.line; l <= hi.line; l++)
          lines[l]
              .sublist(
                l == lo.line ? lo.token : 0,
                l == hi.line ? hi.token + 1 : lines[l].length,
              )
              .map((t) => t.text)
              .join()
              .trim(),
      ].join(' '),
    );
  }

  /// Line [l] of [cue], a word at a time. Picked words are outlined, and the
  /// outlines of words picked side by side, with the gap between them, merge
  /// into one box.
  Widget _line(Cue cue, int l, String line) {
    final tokens = tokenize(line);
    final rtl = isRtlText(line);
    bool picked(int i) =>
        tokens[i].word &&
        (widget.selected.contains(WordRef(cue.index, l, i)) ||
            _dragged(cue, l, i));
    bool outlined(int i) =>
        i >= 0 &&
        i < tokens.length &&
        (picked(i) ||
            (!tokens[i].word &&
                i > 0 &&
                i < tokens.length - 1 &&
                picked(i - 1) &&
                picked(i + 1)));
    return Wrap(
      alignment: WrapAlignment.center,
      // Words are separate widgets, so an Arabic line must be laid out right to left here.
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      children: [
        for (final (i, t) in tokens.indexed)
          DecoratedBox(
            decoration: outlined(i)
                ? _outline(
                    openLeft: outlined(rtl ? i + 1 : i - 1),
                    openRight: outlined(rtl ? i - 1 : i + 1),
                  )
                : const BoxDecoration(),
            child: Padding(
              padding: t.word ? _wordInset : _gapInset,
              child: t.word
                  ? SubtitleWord(
                      text: t.text,
                      style: _main,
                      onPress: () => setState(
                        () => drag = (
                          cue: cue,
                          from: (line: l, token: i),
                          to: (line: l, token: i),
                        ),
                      ),
                      onReach: () => _reach(cue, l, i),
                    )
                  : Text(t.text, style: _main),
            ),
          ),
      ],
    );
  }

  /// The outline of a picked token, square where it is left open.
  static BoxDecoration _outline({
    required bool openLeft,
    required bool openRight,
  }) {
    const corner = Radius.circular(AppRadii.pick);
    return BoxDecoration(
      border: AppBorders.picked(openLeft: openLeft, openRight: openRight),
      borderRadius: BorderRadius.horizontal(
        left: openLeft ? Radius.zero : corner,
        right: openRight ? Radius.zero : corner,
      ),
    );
  }

  /// Room for the outline, kept around every token whether picked or not, so
  /// picking a word does not move the line.
  static const _wordInset = EdgeInsets.all(AppScale.s4);
  static const _gapInset = EdgeInsets.symmetric(vertical: AppScale.s4);

  @override
  Widget build(BuildContext context) {
    if (shown.isEmpty && shownNative.isEmpty) return const SizedBox.shrink();
    Widget text = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final cue in shown)
          for (final (l, line) in cue.text.split('\n').indexed)
            _line(cue, l, line),
        for (final cue in shownNative)
          Text(
            cue.text,
            textAlign: TextAlign.center,
            textDirection: widget.nativeRtl
                ? TextDirection.rtl
                : TextDirection.ltr,
            style: _native,
          ),
      ],
    );
    // The release reaches here wherever the pointer is, as the press began inside.
    text = Listener(
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => setState(() => drag = null),
      child: text,
    );
    if (widget.blur && !hover) {
      text = ImageFiltered(imageFilter: AppBlur.subtitle, child: text);
    }
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ColorManager.scrimOverlay,
          borderRadius: BorderRadius.circular(AppRadii.subtitle),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppScale.s18,
            vertical: AppScale.s8,
          ),
          child: text,
        ),
      ),
    );
  }
}

/// A word's place in a cue: its line, and its token in that line.
typedef _Spot = ({int line, int token});

final _main = AppTextStyles.onPicture(
  size: AppFontSize.s30,
).copyWith(height: AppLineHeight.tight, fontWeight: FontWeightManager.medium);

final _native = AppTextStyles.arabic.copyWith(
  fontSize: AppFontSize.s23,
  height: AppLineHeight.base,
  color: ColorManager.translation,
);
