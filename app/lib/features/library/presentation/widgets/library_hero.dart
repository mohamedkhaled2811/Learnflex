import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/gradient_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/format/clock.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/library/domain/entities/library_folder.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/domain/entities/resume_point.dart';
import 'package:learnflex/features/library/presentation/library_labels.dart';

/// The plum-lit backdrop the header and the hero sit on.
class HeroBackdrop extends StatelessWidget {
  const HeroBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: ColorManager.libraryBase,
      gradient: LibraryGradients.heroGlow,
    ),
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: LibraryGradients.heroShadeLeft),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LibraryGradients.heroShadeBottom,
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LibraryGradients.heroShadeTop,
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// The folder's title and the video to go on with: where the learner stopped,
/// or the next one they have not watched; beside it, the words coming up.
class LibraryHero extends StatelessWidget {
  const LibraryHero({
    super.key,
    required this.folder,
    required this.gutter,
    required this.onLibrary,
    required this.onFolder,
    required this.onPlay,
    this.video,
    this.level,
    this.nativeRtl = false,
  });

  final LibraryFolder folder;
  final double gutter;

  /// The video the hero offers; null in a folder without videos.
  final LibraryVideo? video;

  /// The learner's level, shown beside the video's numbers.
  final String? level;

  /// Whether translations read right to left.
  final bool nativeRtl;

  /// The breadcrumb's "Library": choose another folder.
  final VoidCallback onLibrary;

  /// A breadcrumb folder: go there.
  final ValueChanged<String> onFolder;

  /// Plays [video]: `resume` true to go on, false to start over; `prewatch`
  /// false to go straight to playing.
  final void Function(LibraryVideo video, {bool? resume, bool prewatch}) onPlay;

  @override
  Widget build(BuildContext context) {
    final resume = folder.resume;
    final v = video;
    final upcoming = resume != null && v?.path == resume.path ? resume : null;
    final aside = upcoming == null || upcoming.words.isEmpty
        ? null
        : _ComingUp(
            resume: upcoming,
            nativeRtl: nativeRtl,
            onPreview: () => onPlay(v!, resume: true),
          );
    final text = _HeroText(
      folder: folder,
      video: v,
      resuming: upcoming != null,
      level: level,
      onLibrary: onLibrary,
      onFolder: onFolder,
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
    required this.folder,
    required this.video,
    required this.resuming,
    required this.level,
    required this.onLibrary,
    required this.onFolder,
    required this.onPlay,
  });

  final LibraryFolder folder;
  final LibraryVideo? video;
  final bool resuming;
  final String? level;
  final VoidCallback onLibrary;
  final ValueChanged<String> onFolder;
  final void Function(LibraryVideo video, {bool? resume, bool prewatch}) onPlay;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final v = video;
    final parent = folder.parent;
    // A show's folder titles its seasons; a folder at the top titles itself.
    final title = parent?.name ?? folder.name;
    final width = MediaQuery.sizeOf(context).width;
    final titleSize = (width * .06).clamp(AppFontSize.s44, AppFontSize.s72);
    const chevron = Icon(
      AppIcons.forward,
      size: AppScale.s14,
      color: ColorManager.muted,
    );
    final stats = <Widget>[
      if (v?.knownPercent != null)
        Text(
          l10n.knownPercent(v!.knownPercent!),
          style: AppTextStyles.semiBold(color: ColorManager.translation),
        ),
      if (v?.newWords != null) Text(l10n.newWordsCount(v!.newWords!)),
      if (level != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppScale.s6),
          decoration: BoxDecoration(
            border: AppBorders.level,
            borderRadius: BorderRadius.circular(AppRadii.level),
          ),
          child: Text(
            level!,
            style: AppTextStyles.sized(
              AppFontSize.s13,
              color: ColorManager.text,
            ),
          ),
        ),
      if (v?.duration != null)
        Text(l10n.minutesShort(wholeMinutes(v!.duration!))),
      if (v != null && v.subtitles.isNotEmpty)
        Text(l10n.subtitlesList(v.subtitles.join(' · '))),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          child: Wrap(
            spacing: AppScale.s8,
            runSpacing: AppScale.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Crumb(l10n.library, onTap: onLibrary),
              if (parent != null) ...[
                chevron,
                _Crumb(parent.name, onTap: () => onFolder(parent.path)),
              ],
              chevron,
              Text(
                folder.name,
                style: AppTextStyles.sized(
                  AppFontSize.s14,
                  color: ColorManager.text,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppScale.s16),
        Semantics(
          header: true,
          child: Text(
            title,
            style:
                AppTextStyles.bold(
                  size: titleSize,
                  color: ColorManager.white,
                ).copyWith(
                  height: AppLineHeight.single,
                  letterSpacing: AppLetterSpacing.display * titleSize,
                ),
          ),
        ),
        if (v != null) ...[
          const SizedBox(height: AppScale.s16),
          Wrap(
            spacing: AppScale.s14,
            runSpacing: AppScale.s10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (v.status != VideoStatus.watched)
                _Tag(resuming ? l10n.continueTag : l10n.upNext),
              Text(
                '${folder.name} · ${videoTitle(l10n, v)}',
                style: AppTextStyles.semiBold(
                  size: AppFontSize.s20,
                  color: ColorManager.white,
                ),
              ),
            ],
          ),
          if (stats.isNotEmpty) ...[
            const SizedBox(height: AppScale.s16),
            DefaultTextStyle.merge(
              style: AppTextStyles.mutedAt(AppFontSize.s15),
              child: Wrap(
                spacing: AppScale.s16,
                runSpacing: AppScale.s8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: stats,
              ),
            ),
          ],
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
          Wrap(
            spacing: AppScale.s12,
            runSpacing: AppScale.s12,
            children: [
              BigButton(
                label: resuming ? l10n.resume : l10n.play,
                icon: AppIcons.play,
                primary: true,
                onPressed: () => onPlay(
                  v,
                  resume: resuming ? true : null,
                  prewatch: !resuming,
                ),
              ),
              if (resuming)
                BigButton(
                  label: l10n.startOver,
                  icon: AppIcons.replay,
                  onPressed: () => onPlay(v, resume: false, prewatch: false),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// A breadcrumb that goes somewhere: muted, white under the pointer.
class _Crumb extends StatefulWidget {
  const _Crumb(this.label, {required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_Crumb> createState() => _CrumbState();
}

class _CrumbState extends State<_Crumb> {
  bool hover = false;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Text(
          widget.label,
          style: AppTextStyles.sized(
            AppFontSize.s14,
            color: hover ? ColorManager.white : ColorManager.muted,
          ),
        ),
      ),
    ),
  );
}

/// "Continue" or "Up next", in the translation blue.
class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppScale.s10,
      vertical: AppScale.s3,
    ),
    decoration: BoxDecoration(
      color: ColorManager.translation,
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    child: Text(
      text,
      style: AppTextStyles.semiBold(
        size: AppFontSize.s12,
        color: ColorManager.onWhite,
      ),
    ),
  );
}

/// A 4 px progress rail.
class ProgressLine extends StatelessWidget {
  const ProgressLine({
    super.key,
    required this.value,
    this.color = ColorManager.progress,
    this.track = ColorManager.track,
  });

  final double value;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadii.track),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1),
      minHeight: AppScale.s4,
      color: color,
      backgroundColor: track,
    ),
  );
}

/// The 52 px pill buttons of the hero: white "Resume", glass "Start over".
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
