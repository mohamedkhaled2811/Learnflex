import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/widgets/clip_view.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/cubit/review_state.dart';
import 'package:learnflex/features/review/presentation/review_intervals.dart';

/// One due word at a time: the line and its clip, then the answer, then a grade.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.nativeRtl});

  final bool nativeRtl;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  KeyEventResult onKey(FocusNode _, KeyEvent k) {
    if (k is! KeyDownEvent) return KeyEventResult.ignored;
    final key = k.logicalKey;
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.enter) {
      context.read<ReviewCubit>().reveal();
      return KeyEventResult.handled;
    }
    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ];
    final i = digits.indexOf(key);
    if (i < 0) return KeyEventResult.ignored;
    saveGrade(grades[i].rating);
    return KeyEventResult.handled;
  }

  Future<void> saveGrade(String rating) async {
    final message = await context.read<ReviewCubit>().grade(rating);
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Couldn't save the grade: $message")),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Backdrop(
      child: Focus(
        autofocus: true,
        onKeyEvent: onKey,
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSize.inset),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: GlassPanel(
                      padding: const EdgeInsets.all(26),
                      child: BlocBuilder<ReviewCubit, ReviewState>(
                        builder: (context, state) => _card(state),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: AppSize.inset,
                left: AppSize.inset,
                child: GlassPanel(
                  radius: 22,
                  child: CtlButton(
                    label: 'Back to vocabulary',
                    onPressed: () => Navigator.pop(context),
                    child: const Icon(Icons.chevron_left_rounded),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _card(ReviewState state) {
    final e = state.current;
    final dir = widget.nativeRtl ? TextDirection.rtl : TextDirection.ltr;
    if (state.loading) {
      return const LinearProgressIndicator(minHeight: 2);
    }
    if (state.error case final String error) {
      return Text(
        "Couldn't load the review: $error",
        style: const TextStyle(color: Colors.redAccent),
      );
    }
    if (e == null) return _Done(reviewed: state.done);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Eyebrow(
            'Review · ${state.done + 1} of ${state.done + state.entries.length}',
          ),
        ),
        const SizedBox(height: 18),
        ClipView(
          key: ValueKey(e.id),
          path: e.mediaPath ?? '',
          from: e.clipFrom,
          to: e.clipTo,
          playable: e.canPlay,
          sentence: e.sentence,
          term: e.term,
        ),
        const SizedBox(height: 18),
        if (!state.revealed)
          Center(
            child: PillButton(
              label: 'Show answer  (Space)',
              onPressed: () => context.read<ReviewCubit>().reveal(),
            ),
          )
        else ...[
          Text(
            e.term,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
          if (e.ipa case final String ipa when ipa.isNotEmpty)
            Text(
              ipa,
              textAlign: TextAlign.center,
              style: const TextStyle(color: ColorManager.muted, fontSize: 13.5),
            ),
          const SizedBox(height: 4),
          Text(
            e.translation,
            textAlign: TextAlign.center,
            textDirection: dir,
            style: AppText.arabic.copyWith(
              fontSize: 17,
              color: ColorManager.translation,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            e.explanation,
            textAlign: TextAlign.center,
            textDirection: dir,
            style: AppText.arabic.copyWith(
              fontSize: 14.5,
              color: ColorManager.muted,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (final (i, g) in grades.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _GradeButton(
                    label: g.label,
                    color: g.color,
                    hint: switch (state.preview[g.rating]) {
                      final int seconds => interval(seconds),
                      _ => 'key ${i + 1}',
                    },
                    onPressed: state.grading ? null : () => saveGrade(g.rating),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Intervals come from FSRS: each word gets its own.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ColorManager.muted, fontSize: 12.5),
          ),
        ],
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
    final shape = BorderRadius.circular(14);
    return Material(
      color: Colors.white.withValues(alpha: .04),
      shape: RoundedRectangleBorder(
        borderRadius: shape,
        side: const BorderSide(color: ColorManager.glassBorder),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: shape,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                hint,
                style: const TextStyle(
                  fontSize: 12,
                  color: ColorManager.muted,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.reviewed});

  final int reviewed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(
        Icons.check_circle_outline_rounded,
        size: 40,
        color: ColorManager.good,
      ),
      const SizedBox(height: 10),
      Text(
        reviewed == 0
            ? 'Nothing is due right now.'
            : 'Done for now: $reviewed reviewed.',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 4),
      const Text(
        'Words come back when they are due again.',
        style: TextStyle(color: ColorManager.muted),
      ),
    ],
  );
}
