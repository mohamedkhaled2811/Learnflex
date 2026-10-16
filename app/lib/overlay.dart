import 'dart:async';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/blur_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/utils/text_direction.dart';
import 'package:learnflex/features/subtitles/domain/entities/cue.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_token.dart';
import 'package:learnflex/features/subtitles/domain/entities/word_ref.dart';
import 'package:media_kit/media_kit.dart';

/// The subtitle line(s) on screen, drawn by the app so every word is clickable.
/// Rebuilds only when the set of lines on screen changes, not on every position tick.
class SubtitleOverlay extends StatefulWidget {
  const SubtitleOverlay({
    super.key,
    required this.player,
    required this.cues,
    required this.native,
    required this.nativeRtl,
    required this.offset,
    required this.blur,
    required this.selected,
    required this.onWord,
  });

  final Player player;
  final List<Cue> cues;

  /// Second line in the native language; empty when off or missing.
  final List<Cue> native;
  final bool nativeRtl;

  /// Shown at cue time + offset; the cue times themselves never change.
  final Duration offset;

  /// Listening practice: text stays blurred until the pointer is over it.
  final bool blur;

  /// Words picked with shift+click.
  final Set<WordRef> selected;
  final void Function(Cue cue, String word, int line, int token) onWord;

  @override
  State<SubtitleOverlay> createState() => _SubtitleOverlayState();
}

class _SubtitleOverlayState extends State<SubtitleOverlay> {
  late final StreamSubscription<Duration> ticks;
  List<Cue> shown = [];
  List<Cue> shownNative = [];
  bool hover = false;

  @override
  void initState() {
    super.initState();
    ticks = widget.player.stream.position.listen(update);
    update(widget.player.state.position);
  }

  @override
  void didUpdateWidget(SubtitleOverlay old) {
    super.didUpdateWidget(old);
    update(widget.player.state.position);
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

  @override
  Widget build(BuildContext context) {
    if (shown.isEmpty && shownNative.isEmpty) return const SizedBox.shrink();
    Widget text = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final cue in shown)
          for (final (l, line) in cue.text.split('\n').indexed)
            Wrap(
              alignment: WrapAlignment.center,
              // Words are separate widgets, so an Arabic line must be laid out right to left here.
              textDirection: isRtlText(line)
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              children: [
                for (final (i, t) in tokenize(line).indexed)
                  t.word
                      ? _Word(
                          t.text,
                          widget.selected.contains(WordRef(cue.index, l, i)),
                          () => widget.onWord(cue, t.text, l, i),
                        )
                      : Text(t.text, style: _main),
              ],
            ),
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
    if (widget.blur && !hover) {
      text = ImageFiltered(
        imageFilter: AppBlur.subtitle,
        child: text,
      );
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

final _main = AppTextStyles.onPicture(
  size: AppFontSize.s30,
).copyWith(height: AppLineHeight.tight, fontWeight: FontWeightManager.medium);

final _native = AppTextStyles.arabic.copyWith(
  fontSize: AppFontSize.s23,
  height: AppLineHeight.base,
  color: ColorManager.translation,
);

class _Word extends StatefulWidget {
  const _Word(this.text, this.selected, this.onTap);

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Word> createState() => _WordState();
}

class _WordState extends State<_Word> {
  bool hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => setState(() => hover = true),
    onExit: (_) => setState(() => hover = false),
    child: GestureDetector(
      onTap: widget.onTap,
      child: Text(
        widget.text,
        style: widget.selected
            ? _main.copyWith(
                backgroundColor: ColorManager.accent.withValues(alpha: .55),
              )
            : hover
            ? _main.copyWith(color: ColorManager.accentSoft)
            : _main,
      ),
    ),
  );
}
