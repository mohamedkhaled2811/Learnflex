import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/clip_view.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/logo_mark.dart';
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
    saveGrade(grades(context.l10n)[i].rating);
    return KeyEventResult.handled;
  }

  Future<void> saveGrade(String rating) async {
    final message = await context.read<ReviewCubit>().grade(rating);
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.couldntSaveGrade(message))),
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
                    constraints: const BoxConstraints(
                      maxWidth: AppSize.dialogMaxWidth,
                    ),
                    child: GlassPanel(
                      padding: const EdgeInsets.all(AppScale.s26),
                      child: BlocBuilder<ReviewCubit, ReviewState>(
                        builder: (context, state) => _card(state),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: AppSize.inset,
                left: 0,
                right: 0,
                // Level with the back button, centered over the card.
                child: SizedBox(
                  height: AppSize.controlButton,
                  child: Center(
                    child: Wordmark(
                      markSize: AppScale.s26,
                      style: AppTextStyles.bold(
                        size: AppFontSize.s20,
                        color: ColorManager.white,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: AppSize.inset,
                left: AppSize.inset,
                child: GlassPanel(
                  radius: AppRadii.control,
                  child: CtlButton(
                    label: context.l10n.backToVocabulary,
                    onPressed: () => Navigator.pop(context),
                    child: const Icon(AppIcons.back),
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
      return const LinearProgressIndicator(minHeight: AppScale.s2);
    }
    if (state.error case final String error) {
      return Text(
        context.l10n.couldntLoadReview(error),
        style: AppTextStyles.error,
      );
    }
    if (e == null) return _Done(reviewed: state.done);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Eyebrow(
            context.l10n.reviewProgress(
              state.done + 1,
              state.done + state.entries.length,
            ),
          ),
        ),
        const SizedBox(height: AppScale.s18),
        ClipView(
          key: ValueKey(e.id),
          path: e.mediaPath ?? '',
          from: e.clipFrom,
          to: e.clipTo,
          playable: e.canPlay,
          sentence: e.sentence,
          term: e.term,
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
            e.term,
            textAlign: TextAlign.center,
            style: AppTextStyles.semiBold(size: AppFontSize.s22),
          ),
          if (e.ipa case final String ipa when ipa.isNotEmpty)
            Text(
              ipa,
              textAlign: TextAlign.center,
              style: AppTextStyles.mutedAt(AppFontSize.s13_5),
            ),
          const SizedBox(height: AppScale.s4),
          Text(
            e.translation,
            textAlign: TextAlign.center,
            textDirection: dir,
            style: AppTextStyles.arabic.copyWith(
              fontSize: AppFontSize.s17,
              color: ColorManager.translation,
            ),
          ),
          const SizedBox(height: AppScale.s4),
          Text(
            e.explanation,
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
                    onPressed: state.grading ? null : () => saveGrade(g.rating),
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
      shape: RoundedRectangleBorder(
        borderRadius: shape,
        side: const BorderSide(color: ColorManager.glassBorder),
      ),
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

class _Done extends StatelessWidget {
  const _Done({required this.reviewed});

  final int reviewed;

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
        reviewed == 0
            ? context.l10n.nothingDue
            : context.l10n.doneForNow(reviewed),
        style: AppTextStyles.semiBold(size: AppFontSize.s18),
      ),
      const SizedBox(height: AppScale.s4),
      Text(context.l10n.wordsComeBack, style: AppTextStyles.muted),
    ],
  );
}
