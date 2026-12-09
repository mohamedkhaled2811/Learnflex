import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/motion_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/input/shortcuts_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/clip_view.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/highlighted_line.dart';
import 'package:learnflex/core/widgets/logo_mark.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/cubit/review_state.dart';
import 'package:learnflex/features/review/presentation/review_intervals.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// What the review route opens: one film's words, or everything due when
/// [film] is null, and whether the learner's language is written right to
/// left.
typedef ReviewRequest = ({String? film, bool nativeRtl});

/// A review session, one film at a time: the film's words on a timeline at the
/// side and as a column of cards, the word being reviewed open among them. In a
/// session of everything due the next film's first word shows below the last
/// card. Pops with true when the learner asks to review another film.
///
/// Standalone it is a page of its own; embedded in the library's tabs it
/// drops its scaffold, ground and top bar, which the shell above it gives.
/// Space plays or pauses the clip, Enter shows the answer, 1–4 grade it.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    super.key,
    required this.nativeRtl,
    this.embedded = false,
    this.active = true,
  });

  final bool nativeRtl;

  /// Drawn inside the library's page rather than as a page of its own.
  final bool embedded;

  /// Whether this screen is the one on show. As a tab it stays mounted
  /// offstage, so while another tab shows the keys are not ours and the
  /// clip does not play on unseen.
  final bool active;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  static const _timelineWidth = AppScale.s260;
  static const _columnWidth = AppScale.s640;

  /// One key per card, by index in the session, to scroll a card into view.
  final _cards = <int, GlobalKey>{};

  GlobalKey _cardKey(int index) => _cards.putIfAbsent(index, GlobalKey.new);

  /// The clip of the card being reviewed, turned by Space from here.
  final _clip = ClipController();

  /// The last key [_onKey] ran something for, kept back from the focused
  /// widget by the [FocusScope] in [build] — the player's own guard, for
  /// the same reason: a key answered here must not also press whatever
  /// button holds the focus.
  KeyEvent? _ran;

  @override
  void initState() {
    super.initState();
    // On `HardwareKeyboard`, before the focus tree, so a focused button or
    // the clip's video cannot swallow the keys — on Windows either could
    // take the focus and leave Space dead. It comes off again in dispose,
    // and while another tab or route is on show it answers nothing.
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent e) {
    final ran = _runKey(e);
    if (ran) _ran = e;
    return ran;
  }

  bool _runKey(KeyEvent e) {
    if (e is! KeyDownEvent || e is KeyRepeatEvent) return false;
    if (!widget.active) return false;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused?.findAncestorStateOfType<EditableTextState>() != null) {
      return false;
    }
    final key = e.logicalKey;
    if (key == AppKeys.playPause) {
      unawaited(_clip.toggle());
      return true;
    }
    final cubit = context.read<ReviewCubit>();
    if (key == AppKeys.reveal) {
      if (cubit.state.revealed) return false;
      cubit.reveal();
      return true;
    }
    final i = AppKeys.grades.indexOf(key);
    if (i < 0) return false;
    unawaited(saveGrade(grades(context.l10n)[i].rating));
    return true;
  }

  Future<void> saveGrade(String rating) async {
    final message = await context.read<ReviewCubit>().grade(rating);
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.couldntSaveGrade(message))),
    );
  }

  /// Brings the card of the word being reviewed to the top of the column.
  void showCurrent(ReviewState state) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final card = _cards[state.position]?.currentContext;
        if (card == null || !card.mounted) return;
        Scrollable.ensureVisible(card, duration: AppMotion.quick);
      });

  @override
  Widget build(BuildContext context) {
    final body = FocusScope(
      autofocus: true,
      onKeyEvent: (_, e) => identical(e, _ran)
          ? KeyEventResult.handled
          : KeyEventResult.ignored,
      child: Padding(
        padding: const EdgeInsets.all(AppSize.inset),
        child: Column(
          children: [
            if (!widget.embedded) ...[
              _topBar(),
              const SizedBox(height: AppScale.s18),
            ],
            Expanded(
              child: BlocConsumer<ReviewCubit, ReviewState>(
                listenWhen: (a, b) =>
                    a.position != b.position || a.entries != b.entries,
                listener: (_, state) => showCurrent(state),
                builder: (_, state) => _body(state),
              ),
            ),
          ],
        ),
      ),
    );
    // Embedded, the shell's ground and header stand in for this page's own.
    if (widget.embedded) return body;
    return Scaffold(
      body: Backdrop(child: SafeArea(child: body)),
    );
  }

  Widget _topBar() => SizedBox(
    height: AppSize.controlButton,
    child: Stack(
      children: [
        Center(
          child: Wordmark(
            markSize: AppScale.s26,
            style: AppTextStyles.bold(
              size: AppFontSize.s20,
              color: ColorManager.white,
            ),
          ),
        ),
        GlassPanel(
          radius: AppRadii.control,
          child: CtlButton(
            label: context.l10n.backToVocabulary,
            onPressed: () => Navigator.pop(context),
            child: const Icon(AppIcons.back),
          ),
        ),
      ],
    ),
  );

  Widget _body(ReviewState state) {
    Widget panel(Widget child) => Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSize.dialogMaxWidth),
          child: GlassPanel(
            padding: const EdgeInsets.all(AppScale.s26),
            child: child,
          ),
        ),
      ),
    );
    if (state.loading && state.entries.isEmpty) {
      return panel(const LinearProgressIndicator(minHeight: AppScale.s2));
    }
    if (state.error case final String error) {
      return panel(
        Text(context.l10n.couldntLoadReview(error), style: AppTextStyles.error),
      );
    }
    if (state.current == null) {
      return panel(
        state.film == null ? _Done(state: state) : _FilmDone(state: state),
      );
    }
    final film = state.filmAt(state.position);
    final next = state.film == null && film.end + 1 < state.entries.length
        ? film.end + 1
        : null;
    final cubit = context.read<ReviewCubit>();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _timelineWidth,
          child: _Timeline(state: state, start: film.start, end: film.end),
        ),
        const SizedBox(width: AppScale.s28),
        SizedBox(
          width: _columnWidth,
          child: Column(
            children: [
              _FilmBar(state: state, start: film.start, end: film.end),
              const SizedBox(height: AppScale.s10),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = film.start; i <= film.end; i++)
                        Padding(
                          key: _cardKey(i),
                          padding: const EdgeInsets.only(bottom: AppScale.s14),
                          child: _card(state, i),
                        ),
                      if (next != null) ...[
                        _NextFilm(state: state, start: next),
                        const SizedBox(height: AppScale.s14),
                        Opacity(
                          opacity: AppOpacity.dim,
                          child: _WaitingCard(
                            key: _cardKey(next),
                            entry: state.entries[next],
                            onSelect: () => cubit.select(next),
                            onOpen: () => cubit
                              ..select(next)
                              ..reveal(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(ReviewState state, int index) {
    final entry = state.entries[index];
    if (index == state.position) {
      return _CurrentCard(
        state: state,
        entry: entry,
        nativeRtl: widget.nativeRtl,
        onGrade: saveGrade,
        clip: _clip,
        active: widget.active,
      );
    }
    if (state.graded[entry.id] case final String rating) {
      return _GradedCard(
        entry: entry,
        rating: rating,
        nativeRtl: widget.nativeRtl,
      );
    }
    final cubit = context.read<ReviewCubit>();
    return _WaitingCard(
      entry: entry,
      onSelect: () => cubit.select(index),
      onOpen: () => cubit
        ..select(index)
        ..reveal(),
    );
  }
}

/// The film's words down the side, from its first to its last: when each is
/// said, graded ones ticked off and the one being reviewed marked. A word not
/// yet graded opens when tapped.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.state,
    required this.start,
    required this.end,
  });

  final ReviewState state;
  final int start, end;

  @override
  Widget build(BuildContext context) {
    final count = end - start + 1;
    final cubit = context.read<ReviewCubit>();
    return GlassPanel(
      padding: const EdgeInsets.symmetric(
        vertical: AppScale.s18,
        horizontal: AppScale.s14,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppScale.s8),
            child: Eyebrow(
              state.film == null
                  ? context.l10n.dueInFilm(count)
                  : context.l10n.learningInFilm(count),
            ),
          ),
          const SizedBox(height: AppScale.s10),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (var i = start; i <= end; i++)
                  _TimelineWord(
                    entry: state.entries[i],
                    current: i == state.position,
                    graded: state.graded.containsKey(state.entries[i].id),
                    prevGraded:
                        i > start &&
                        state.graded.containsKey(state.entries[i - 1].id),
                    first: i == start,
                    last: i == end,
                    onTap: () => cubit.select(i),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineWord extends StatelessWidget {
  const _TimelineWord({
    required this.entry,
    required this.current,
    required this.graded,
    required this.prevGraded,
    required this.first,
    required this.last,
    required this.onTap,
  });

  final VocabEntry entry;
  final bool current, graded, prevGraded, first, last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The line under a graded word takes the dot's green, so the stretch
    // already reviewed reads as done all the way to the word in hand.
    Widget line(bool hidden, bool done) => Expanded(
      child: Container(
        width: AppScale.s2,
        color: hidden
            ? null
            : done
            ? ColorManager.known
            : ColorManager.track,
      ),
    );
    final dot = current ? AppScale.s12 : AppScale.s8;
    return Material(
      color: current ? ColorManager.fillMax : ColorManager.transparent,
      borderRadius: BorderRadius.circular(AppRadii.notice),
      child: InkWell(
        onTap: graded ? null : onTap,
        borderRadius: BorderRadius.circular(AppRadii.notice),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppScale.s8),
          child: IntrinsicHeight(
            child: Row(
              children: [
                SizedBox(
                  width: AppScale.s14,
                  child: Column(
                    children: [
                      line(first, prevGraded),
                      Container(
                        width: dot,
                        height: dot,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: current
                              ? ColorManager.white
                              : graded
                              ? ColorManager.known
                              : ColorManager.muted,
                        ),
                      ),
                      line(last, graded),
                    ],
                  ),
                ),
                const SizedBox(width: AppScale.s12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppScale.s9),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (entry.start case final Duration at)
                          Text(
                            clock(at),
                            style: AppTextStyles.readout(
                              size: AppFontSize.s11_5,
                            ),
                          ),
                        Text(
                          entry.term,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: current
                              ? AppTextStyles.semiBold(size: AppFontSize.s14)
                              : AppTextStyles.sized(
                                  AppFontSize.s14,
                                  color: graded
                                      ? ColorManager.muted
                                      : ColorManager.text,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The film being reviewed, how far into its words the learner is, and in a
/// session of everything due the buttons to the film before and after.
class _FilmBar extends StatelessWidget {
  const _FilmBar({required this.state, required this.start, required this.end});

  final ReviewState state;
  final int start, end;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ReviewCubit>();
    final all = state.film == null;
    final title = state.entries[start].mediaTitle ?? context.l10n.noFilm;
    final count = end - start + 1;
    Widget step(int by, IconData icon, String label) => IconButton(
      tooltip: label,
      onPressed: state.filmStep(by) == null ? null : () => cubit.stepFilm(by),
      icon: Icon(icon),
    );
    return GlassPanel(
      radius: AppRadii.subtitle,
      child: SizedBox(
        height: AppScale.s52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppScale.s8),
          child: Row(
            children: [
              if (all)
                step(-1, AppIcons.back, context.l10n.previousFilm)
              else
                const SizedBox(width: AppScale.s8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.semiBold(size: AppFontSize.s15),
                ),
              ),
              Text(
                all
                    ? context.l10n.wordOfFilm(state.position - start + 1, count)
                    : context.l10n.learningWordOf(state.position + 1, count),
                style: AppTextStyles.mutedAt(AppFontSize.s13),
              ),
              if (all)
                step(1, AppIcons.forward, context.l10n.nextFilm)
              else
                const SizedBox(width: AppScale.s8),
            ],
          ),
        ),
      ),
    );
  }
}

/// The word being reviewed: its clip, then its answer and the grades.
class _CurrentCard extends StatelessWidget {
  const _CurrentCard({
    required this.state,
    required this.entry,
    required this.nativeRtl,
    required this.onGrade,
    required this.clip,
    required this.active,
  });

  final ReviewState state;
  final VocabEntry entry;
  final bool nativeRtl;
  final ValueChanged<String> onGrade;

  /// Space from the screen above turns this card's clip.
  final ClipController clip;

  /// False while another tab is on show: the clip stays paused.
  final bool active;

  /// Reviewed before it was due: only a film's session holds such words.
  bool get _early {
    final due = entry.dueAt;
    if (state.film == null || due == null) return false;
    return due * Duration.millisecondsPerSecond >
        DateTime.now().millisecondsSinceEpoch;
  }

  @override
  Widget build(BuildContext context) {
    final dir = nativeRtl ? TextDirection.rtl : TextDirection.ltr;
    return GlassPanel(
      padding: const EdgeInsets.all(AppScale.s22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Eyebrow(
                context.l10n.reviewProgress(
                  state.graded.length + 1,
                  state.entries.length,
                ),
              ),
              if (_early) ...[
                const SizedBox(width: AppScale.s8),
                Tag(
                  context.l10n.notDueEarly,
                  color: ColorManager.muted,
                  fill: ColorManager.fillMax,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppScale.s18),
          ClipView(
            key: ValueKey(entry.id),
            path: entry.mediaPath ?? '',
            from: entry.canPlay ? entry.clipFrom : Duration.zero,
            to: entry.canPlay ? entry.clipTo : Duration.zero,
            playable: entry.canPlay,
            sentence: entry.sentence,
            term: entry.term,
            active: active,
            controller: clip,
          ),
          const SizedBox(height: AppScale.s18),
          if (!state.revealed)
            Center(
              child: PillButton(
                label: context.l10n.showAnswer,
                onPressed: () => context.read<ReviewCubit>().reveal(),
              ),
            )
          else ...[
            Text(
              entry.term,
              textAlign: TextAlign.center,
              style: AppTextStyles.semiBold(size: AppFontSize.s22),
            ),
            if (entry.ipa case final String ipa when ipa.isNotEmpty)
              Text(
                ipa,
                textAlign: TextAlign.center,
                style: AppTextStyles.mutedAt(AppFontSize.s13_5),
              ),
            const SizedBox(height: AppScale.s4),
            Text(
              entry.translation,
              textAlign: TextAlign.center,
              textDirection: dir,
              style: AppTextStyles.arabic.copyWith(
                fontSize: AppFontSize.s17,
                color: ColorManager.translation,
              ),
            ),
            const SizedBox(height: AppScale.s4),
            Text(
              entry.explanation,
              textAlign: TextAlign.center,
              textDirection: dir,
              style: AppTextStyles.arabic.copyWith(
                fontSize: AppFontSize.s14_5,
                color: ColorManager.muted,
              ),
            ),
            const SizedBox(height: AppScale.s18),
            Row(
              children: [
                for (final (i, g) in grades(context.l10n).indexed) ...[
                  if (i > 0) const SizedBox(width: AppScale.s8),
                  Expanded(
                    child: _GradeButton(
                      label: g.label,
                      color: g.color,
                      hint: switch (state.preview[g.rating]) {
                        final int seconds => interval(context.l10n, seconds),
                        _ => context.l10n.keyHint(i + 1),
                      },
                      onPressed: state.grading ? null : () => onGrade(g.rating),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppScale.s18),
            Text(
              context.l10n.fsrsBlurb,
              textAlign: TextAlign.center,
              style: AppTextStyles.mutedAt(AppFontSize.s12_5),
            ),
          ],
        ],
      ),
    );
  }
}

/// A word still to grade, closed: when it is said and its line. Tapping it
/// makes it the word being reviewed; opening it does so with the answer up.
class _WaitingCard extends StatelessWidget {
  const _WaitingCard({
    super.key,
    required this.entry,
    required this.onSelect,
    required this.onOpen,
  });

  final VocabEntry entry;
  final VoidCallback onSelect, onOpen;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onTap: onSelect,
      child: GlassPanel(
        padding: const EdgeInsets.all(AppScale.s18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (entry.start case final Duration at)
              Text(
                clock(at),
                style: AppTextStyles.readout(size: AppFontSize.s12),
              ),
            const SizedBox(height: AppScale.s8),
            HighlightedLine(
              sentence: entry.sentence,
              term: entry.term,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppScale.s14),
            Center(
              child: PillButton(
                label: context.l10n.showAnswerShort,
                ghost: true,
                onPressed: onOpen,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A word graded in this session: the word, its translation and its grade.
class _GradedCard extends StatelessWidget {
  const _GradedCard({
    required this.entry,
    required this.rating,
    required this.nativeRtl,
  });

  final VocabEntry entry;
  final String rating;
  final bool nativeRtl;

  @override
  Widget build(BuildContext context) {
    final grade = grades(context.l10n).firstWhere((g) => g.rating == rating);
    return GlassPanel(
      padding: const EdgeInsets.symmetric(
        horizontal: AppScale.s18,
        vertical: AppScale.s14,
      ),
      child: Row(
        children: [
          const Icon(
            AppIcons.checkCircle,
            size: AppScale.s18,
            color: ColorManager.good,
          ),
          const SizedBox(width: AppScale.s10),
          Text(
            entry.term,
            style: AppTextStyles.semiBold(size: AppFontSize.s15),
          ),
          const SizedBox(width: AppScale.s12),
          Expanded(
            child: Text(
              entry.translation,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: nativeRtl ? TextDirection.rtl : TextDirection.ltr,
              style: AppTextStyles.arabic.copyWith(
                fontSize: AppFontSize.s14_5,
                color: ColorManager.translation,
              ),
            ),
          ),
          Text(
            grade.label,
            style: AppTextStyles.semiBold(
              size: AppFontSize.s13_5,
              color: grade.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// The line between the last card of a film and the next film's first word.
class _NextFilm extends StatelessWidget {
  const _NextFilm({required this.state, required this.start});

  final ReviewState state;
  final int start;

  @override
  Widget build(BuildContext context) {
    final film = state.filmAt(start);
    const rule = Expanded(child: Divider(color: ColorManager.track));
    return Row(
      children: [
        rule,
        const SizedBox(width: AppScale.s10),
        Eyebrow(context.l10n.nextFilm),
        const SizedBox(width: AppScale.s10),
        Flexible(
          child: Text(
            state.entries[start].mediaTitle ?? context.l10n.noFilm,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.semiBold(size: AppFontSize.s14),
          ),
        ),
        const SizedBox(width: AppScale.s10),
        Text(
          context.l10n.filmDueCount(film.end - film.start + 1),
          style: AppTextStyles.medium(
            size: AppFontSize.s13,
            color: ColorManager.expression,
          ),
        ),
        const SizedBox(width: AppScale.s10),
        rule,
      ],
    );
  }
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.label,
    required this.color,
    required this.hint,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final String hint;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(AppRadii.subtitle);
    return Material(
      color: ColorManager.fillFaint,
      shape: AppBorders.grade,
      child: InkWell(
        onTap: onPressed,
        borderRadius: shape,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: AppScale.s10,
            horizontal: AppScale.s4,
          ),
          child: Column(
            children: [
              Text(
                label,
                style: AppTextStyles.semiBold(
                  size: AppFontSize.s14_5,
                  color: color,
                ),
              ),
              const SizedBox(height: AppScale.s2),
              Text(hint, style: AppTextStyles.readout(size: AppFontSize.s12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The end of a session of everything due.
class _Done extends StatelessWidget {
  const _Done({required this.state});

  final ReviewState state;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(
        AppIcons.checkCircle,
        size: AppScale.s40,
        color: ColorManager.good,
      ),
      const SizedBox(height: AppScale.s10),
      Text(
        state.done == 0
            ? context.l10n.nothingDue
            : context.l10n.doneForNow(state.done),
        style: AppTextStyles.semiBold(size: AppFontSize.s18),
      ),
      const SizedBox(height: AppScale.s4),
      Text(context.l10n.wordsComeBack, style: AppTextStyles.muted),
      if (state.done > 0) ...[
        const SizedBox(height: AppScale.s10),
        Text(
          context.l10n.sessionStats(state.known, state.relearning),
          style: AppTextStyles.mutedAt(AppFontSize.s13_5),
        ),
      ],
    ],
  );
}

/// The end of a film's session: how many of its words became known, and where
/// to go next.
class _FilmDone extends StatelessWidget {
  const _FilmDone({required this.state});

  final ReviewState state;

  @override
  Widget build(BuildContext context) {
    final title = state.entries.isEmpty
        ? context.l10n.noFilm
        : state.entries.first.mediaTitle ?? context.l10n.noFilm;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          AppIcons.checkCircle,
          size: AppScale.s40,
          color: ColorManager.good,
        ),
        const SizedBox(height: AppScale.s10),
        Text(
          context.l10n.filmDone(title, state.entries.length),
          textAlign: TextAlign.center,
          style: AppTextStyles.semiBold(size: AppFontSize.s18),
        ),
        if (state.known > 0) ...[
          const SizedBox(height: AppScale.s4),
          Text(
            context.l10n.filmDoneKnown(state.known),
            style: AppTextStyles.muted,
          ),
        ],
        const SizedBox(height: AppScale.s18),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PillButton(
              label: context.l10n.reviewAnotherFilm,
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(width: AppScale.s10),
            PillButton(
              label: context.l10n.backToVocabulary,
              ghost: true,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ],
    );
  }
}
