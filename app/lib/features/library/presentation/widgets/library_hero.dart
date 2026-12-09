import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/gradient_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/lab/design_lab.dart';
import 'package:learnflex/core/design/lab/lab_surface.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/media_library.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';
import 'package:learnflex/features/library/presentation/library_labels.dart';

/// The plum-lit backdrop the header and the hero sit on, with the muted
/// preview of the featured video between the glow and the shades when there
/// is one: the picture fills the hero, and the shades keep its text readable
/// and fade it into the page below. Tapping anywhere on it plays the featured
/// video; the controls drawn over it keep their own taps.
class HeroBackdrop extends StatelessWidget {
  const HeroBackdrop({
    super.key,
    this.video,
    this.onTap,
    this.tapLabel,
    required this.child,
  });

  /// The muted preview behind the shades, or null for none.
  final Widget? video;

  /// Plays the featured video; null makes the hero inert.
  final VoidCallback? onTap;

  /// What the tap is called out as: resuming, or playing.
  final String? tapLabel;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    Widget content = Stack(
      children: [
        if (video != null) Positioned.fill(child: video!),
        // The stack loosens its children's constraints, so the shades ask for
        // the hero's height themselves: without this the content huddles at
        // the top instead of filling the hero.
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: LibrarySize.heroMinHeight,
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LibraryGradients.heroShadeLeft,
            ),
            child: ValueListenableBuilder<DesignLabState>(
              valueListenable: DesignLab.state,
              builder: (context, lab, _) {
                final solid = lab.background.color;
                // The picture fades into the ground it sits on: the library's
                // base under its gradient, the chosen solid under it.
                final bottom = solid == null
                    ? LibraryGradients.heroShadeBottom
                    : LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [solid, solid.withValues(alpha: 0)],
                        stops: const [0, .38],
                      );
                return DecoratedBox(
                  decoration: BoxDecoration(gradient: bottom),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LibraryGradients.heroShadeTop,
                    ),
                    child: child,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
    final tap = onTap;
    if (tap != null) {
      // Above the shades, which hit-test for themselves and would turn the
      // tap away from the picture below; translucent, so the controls under
      // it still take their own taps.
      content = Semantics(
        explicitChildNodes: true,
        button: true,
        label: tapLabel ?? '',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: tap,
            child: content,
          ),
        ),
      );
    }
    // The design lab's ground: its gradient, or its solid colour, with the
    // picture and shades kept either way.
    return LabSurface(
      gradient: DecoratedBox(
        decoration: const BoxDecoration(
          color: ColorManager.libraryBase,
          gradient: LibraryGradients.heroGlow,
        ),
        child: content,
      ),
      child: content,
    );
  }
}

/// The library's video to go on with: where the learner stopped, or the next
/// one they have not watched; beside it, the words coming up.
class LibraryHero extends StatelessWidget {
  const LibraryHero({
    super.key,
    required this.library,
    required this.gutter,
    required this.onPlay,
    this.nativeRtl = false,
  });

  final MediaLibrary library;
  final double gutter;

  /// Whether translations read right to left.
  final bool nativeRtl;

  /// Plays [video]: `resume` true to go on, false to start over; `prewatch`
  /// false to go straight to playing.
  final void Function(LibraryVideo video, {bool? resume, bool prewatch}) onPlay;

  @override
  Widget build(BuildContext context) {
    final v = library.featured;
    final resume = library.resume;
    final upcoming = resume != null && v?.path == resume.path ? resume : null;
    final aside = upcoming == null || upcoming.words.isEmpty
        ? null
        : _ComingUp(
            resume: upcoming,
            nativeRtl: nativeRtl,
            onPreview: () => onPlay(v!, resume: true),
          );
    final text = _HeroText(
      library: library,
      video: v,
      resuming: upcoming != null,
      onPlay: onPlay,
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: LibrarySize.contentMax),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            gutter,
            AppScale.s72,
            gutter,
            AppScale.s64,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final side =
                  box.maxWidth >=
                  LibrarySize.heroTextMin +
                      AppScale.s32 +
                      LibrarySize.asideWidth;
              if (aside == null) {
                return Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LibrarySize.heroTextMax,
                    ),
                    child: text,
                  ),
                );
              }
              if (!side) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    text,
                    const SizedBox(height: AppScale.s32),
                    aside,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: LibrarySize.heroTextMax,
                        ),
                        child: text,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppScale.s32),
                  SizedBox(width: LibrarySize.asideWidth, child: aside),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HeroText extends StatelessWidget {
  const _HeroText({
    required this.library,
    required this.video,
    required this.resuming,
    required this.onPlay,
  });

  final MediaLibrary library;
  final LibraryVideo? video;
  final bool resuming;
  final void Function(LibraryVideo video, {bool? resume, bool prewatch}) onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = video;
    final folder = v == null ? null : library.folderOf(v.path);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          child: Wrap(
            spacing: AppScale.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.library,
                style: AppTextStyles.sized(
                  AppFontSize.s14,
                  color: ColorManager.muted,
                ),
              ),
              if (folder != null) ...[
                const Icon(
                  AppIcons.forward,
                  size: AppScale.s14,
                  color: ColorManager.muted,
                ),
                Text(
                  folder.name,
                  style: AppTextStyles.sized(
                    AppFontSize.s14,
                    color: ColorManager.text,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (v != null) ...[
          const SizedBox(height: AppScale.s16),
          Text(
            videoTitle(l10n, v),
            style: AppTextStyles.semiBold(
              size: AppFontSize.s20,
              color: ColorManager.white,
            ),
          ),
          if (resuming && v.duration != null) ...[
            const SizedBox(height: AppScale.s16),
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: LibrarySize.heroProgressMax,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ProgressLine(
                      value:
                          v.position.inMilliseconds /
                          v.duration!.inMilliseconds,
                    ),
                  ),
                  const SizedBox(width: AppScale.s14),
                  Flexible(
                    child: Text(
                      '${l10n.positionOf(clock(v.position), clock(v.duration!))}'
                      ' · ${timeLeft(l10n, v)}',
                      style: AppTextStyles.readout(size: AppFontSize.s14),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppScale.s24),
          BigButton(
            label: resuming ? l10n.resume : l10n.play,
            icon: AppIcons.play,
            primary: true,
            onPressed: () =>
                onPlay(v, resume: resuming ? true : null, prewatch: !resuming),
          ),
        ],
      ],
    );
  }
}

/// A 4 px progress rail.
class ProgressLine extends StatelessWidget {
  const ProgressLine({
    super.key,
    required this.value,
    this.color,
    this.track = ColorManager.track,
  });

  final double value;

  /// The filled part's colour, or the progress token when none is given.
  final Color? color;
  final Color track;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadii.track),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1),
      minHeight: AppScale.s4,
      color: color ?? ColorManager.progress,
      backgroundColor: track,
    ),
  );
}

/// The hero's 52 px pill button: white for the one that starts or resumes.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: AppScale.s20),
    label: Text(label),
    style: ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, LibrarySize.bigButton)),
      padding: WidgetStatePropertyAll(
        EdgeInsetsDirectional.only(
          start: primary ? AppScale.s22 : AppScale.s20,
          end: primary ? AppScale.s28 : AppScale.s24,
        ),
      ),
      shape: const WidgetStatePropertyAll(AppBorders.stadium),
      overlayColor: const WidgetStatePropertyAll(ColorManager.transparent),
      foregroundColor: WidgetStatePropertyAll(
        primary ? ColorManager.onWhite : ColorManager.white,
      ),
      iconColor: WidgetStatePropertyAll(
        primary ? ColorManager.onWhite : ColorManager.white,
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered)
            ? (primary ? ColorManager.whiteHover : ColorManager.fillRaisedHover)
            : (primary ? ColorManager.white : ColorManager.fillRaised),
      ),
      textStyle: WidgetStatePropertyAll(
        primary
            ? AppTextStyles.bold(size: AppFontSize.s17)
            : AppTextStyles.semiBold(size: AppFontSize.s17),
      ),
    ),
  );
}

/// The first new words after where the learner stopped.
class _ComingUp extends StatelessWidget {
  const _ComingUp({
    required this.resume,
    required this.nativeRtl,
    required this.onPreview,
  });

  final ResumePoint resume;
  final bool nativeRtl;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      container: true,
      label: l10n.comingUp,
      child: GlassPanel(
        radius: AppRadii.control,
        padding: const EdgeInsets.all(AppScale.s18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.comingUp,
              style: AppTextStyles.semiBold(
                size: AppFontSize.s16,
                color: ColorManager.white,
              ),
            ),
            const SizedBox(height: AppScale.s2),
            Text(
              l10n.comingUpCount(resume.count, resume.minutes),
              style: AppTextStyles.mutedAt(AppFontSize.s13),
            ),
            const SizedBox(height: AppScale.s12),
            for (final w in resume.words)
              Container(
                padding: const EdgeInsets.symmetric(vertical: AppScale.s10),
                decoration: const BoxDecoration(border: AppBorders.aboveRow),
                child: Row(
                  children: [
                    Container(
                      width: AppScale.s8,
                      height: AppScale.s8,
                      decoration: BoxDecoration(
                        color: w.isExpression
                            ? ColorManager.expression
                            : ColorManager.accentSoft,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppScale.s10),
                    Flexible(
                      child: Text(
                        w.term,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.semiBold(
                          size: AppFontSize.s17,
                          color: ColorManager.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppScale.s10),
                    Expanded(
                      child: Text(
                        w.translation,
                        overflow: TextOverflow.ellipsis,
                        textDirection: nativeRtl
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: AppTextStyles.arabic.copyWith(
                          fontSize: AppFontSize.s16,
                          color: ColorManager.translation,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppScale.s10),
                    Text(
                      clock(w.at),
                      style: AppTextStyles.readout(size: AppFontSize.s13),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppScale.s12),
            TextButton(
              onPressed: onPreview,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(AppSize.controlButton),
                shape: AppBorders.stadium,
                backgroundColor: ColorManager.fillButton,
                foregroundColor: ColorManager.white,
                textStyle: AppTextStyles.semiBold(size: AppFontSize.s14),
              ),
              child: Text(l10n.previewBeforeResuming),
            ),
          ],
        ),
      ),
    );
  }
}
