import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/lab/design_lab.dart';
import 'package:learnflex/core/design/lab/lab_palettes.dart';
import 'package:learnflex/core/design/lab/lab_surface.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';

/// Where the preview's timeline has played to, and where a saved word sits,
/// as fractions of its width.
const _played = .42;
const _savedAt = .68;

/// The timeline's parts: the rail, the knob on it, and the saved-word mark.
const _railHeight = AppScale.s2;
const _railTop = AppScale.s3;
const _knob = AppScale.s8;
const _savedDot = AppScale.s6;

/// The play disc in the frame's control bar.
const _disc = AppScale.s24;

/// WCAG minimums: a control's shape wants 3, the text on it 4.5.
const _shapeContrast = 3.0;
const _textContrast = 4.5;

/// The app's parts drawn in the lab's theme, over the lab's background: a
/// player frame with its subtitle line and control bar, a word card and the
/// library's resume strip.
class LabPreview extends StatelessWidget {
  const LabPreview({super.key, required this.lab});

  final DesignLabState lab;

  @override
  Widget build(BuildContext context) {
    final theme = lab.theme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.control),
          child: _Ground(
            background: lab.background,
            child: Padding(
              padding: const EdgeInsets.all(AppScale.s10),
              child: Column(
                children: [
                  _PlayerFrame(theme: theme),
                  const SizedBox(height: AppScale.s8),
                  _WordCard(theme: theme),
                  const SizedBox(height: AppScale.s8),
                  _LibraryStrip(theme: theme),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppScale.s8),
        _Readout(lab: lab),
      ],
    );
  }
}

/// The lab's background behind a preview: the gradient as the app paints it,
/// or the solid colour.
class _Ground extends StatelessWidget {
  const _Ground({required this.background, required this.child});

  final LabBackground background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final solid = background.color;
    if (solid == null) return LabBackdropPaint(child: child);
    return ColoredBox(color: solid, child: child);
  }
}

/// A video still with the subtitle line over it and the control bar under it.
class _PlayerFrame extends StatelessWidget {
  const _PlayerFrame({required this.theme});

  final LabTheme theme;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.subtitle),
      child: AspectRatio(
        aspectRatio: LibrarySize.frameAspect,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // A neutral still: the picture must not tint the theme being judged.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [ColorManager.thumbBase, ColorManager.bg],
                ),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-.7, -.8),
                  radius: 1.1,
                  colors: [ColorManager.fillFaint, ColorManager.transparent],
                ),
              ),
            ),
            Positioned(
              left: AppScale.s10,
              right: AppScale.s10,
              bottom: AppScale.s32,
              child: Column(
                children: [
                  Text(
                    'Das Leben ist schön.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.onPicture(size: AppFontSize.s15),
                  ),
                  Text(
                    'Life is beautiful.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.onPicture(
                      size: AppFontSize.s12_5,
                      color: theme.translation,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppScale.s8,
                  vertical: AppScale.s6,
                ),
                color: ColorManager.scrimOverlay,
                child: Row(
                  children: [
                    _PlayDisc(theme: theme),
                    const SizedBox(width: AppScale.s8),
                    Expanded(child: _Timeline(theme: theme)),
                    const SizedBox(width: AppScale.s8),
                    Text(
                      '02:14',
                      style: AppTextStyles.readout(size: AppFontSize.s11),
                    ),
                    const SizedBox(width: AppScale.s8),
                    const Icon(
                      AppIcons.volumeUp,
                      size: AppScale.s14,
                      color: ColorManager.muted,
                    ),
                    const SizedBox(width: AppScale.s6),
                    const Icon(
                      AppIcons.fullscreen,
                      size: AppScale.s14,
                      color: ColorManager.muted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The round play button in the frame's bar, in the theme's accent.
class _PlayDisc extends StatelessWidget {
  const _PlayDisc({required this.theme});

  final LabTheme theme;

  @override
  Widget build(BuildContext context) => Container(
    width: _disc,
    height: _disc,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: theme.accent, shape: BoxShape.circle),
    child: Icon(AppIcons.play, size: AppScale.s16, color: theme.onAccent),
  );
}

/// The rail, what has played, the knob and a saved word's mark.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.theme});

  final LabTheme theme;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _knob,
    child: LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        return Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: _railTop,
              child: Container(
                height: _railHeight,
                decoration: BoxDecoration(
                  color: ColorManager.track,
                  borderRadius: BorderRadius.circular(AppRadii.track),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: _railTop,
              width: width * _played,
              child: Container(
                height: _railHeight,
                decoration: BoxDecoration(
                  color: theme.progress,
                  borderRadius: BorderRadius.circular(AppRadii.track),
                ),
              ),
            ),
            Positioned(
              left: width * _savedAt,
              top: 0,
              child: Container(
                width: _savedDot,
                height: _savedDot,
                decoration: const BoxDecoration(
                  color: ColorManager.saved,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              left: width * _played - _knob / 2,
              top: 0,
              child: Container(
                width: _knob,
                height: _knob,
                decoration: const BoxDecoration(
                  color: ColorManager.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// A saved word: its tag, its translation, and the actions under it.
class _WordCard extends StatelessWidget {
  const _WordCard({required this.theme});

  final LabTheme theme;

  @override
  Widget build(BuildContext context) => GlassPanel(
    radius: AppRadii.notice,
    padding: const EdgeInsets.all(AppScale.s10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: AppScale.s8,
              height: AppScale.s8,
              decoration: BoxDecoration(
                color: theme.accentSoft,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppScale.s8),
            Expanded(
              child: Text(
                'die Schönheit',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.semiBold(
                  size: AppFontSize.s14,
                  color: ColorManager.white,
                ),
              ),
            ),
            Tag(
              'expression',
              color: ColorManager.expression,
              fill: ColorManager.expressionTagFill,
            ),
          ],
        ),
        const SizedBox(height: AppScale.s2),
        Row(
          children: [
            Expanded(
              child: Text(
                'beauty · what makes something pleasing',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.regular(
                  size: AppFontSize.s12,
                  color: theme.translation,
                ).copyWith(fontStyle: FontStyle.italic),
              ),
            ),
            const SizedBox(width: AppScale.s8),
            Text('00:42', style: AppTextStyles.readout(size: AppFontSize.s11)),
          ],
        ),
        const SizedBox(height: AppScale.s8),
        Row(
          children: [
            _AccentPill(
              theme: theme,
              icon: AppIcons.checkRounded,
              label: 'Mark known',
            ),
            const SizedBox(width: AppScale.s6),
            const _GhostPill(icon: AppIcons.play, label: 'Play clip'),
          ],
        ),
      ],
    ),
  );
}

/// The library's featured video: where the learner is, and the way back in.
class _LibraryStrip extends StatelessWidget {
  const _LibraryStrip({required this.theme});

  final LabTheme theme;

  @override
  Widget build(BuildContext context) => GlassPanel(
    radius: AppRadii.notice,
    padding: const EdgeInsets.all(AppScale.s10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Continue watching',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.semiBold(
                  size: AppFontSize.s13,
                  color: ColorManager.white,
                ),
              ),
            ),
            Text(
              '12 min left',
              style: AppTextStyles.mutedAt(AppFontSize.s11),
            ),
          ],
        ),
        const SizedBox(height: AppScale.s6),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.track),
          child: LinearProgressIndicator(
            value: .62,
            minHeight: AppScale.s4,
            color: theme.progress,
            backgroundColor: ColorManager.track,
          ),
        ),
        const SizedBox(height: AppScale.s10),
        Row(
          children: [
            _AccentPill(theme: theme, icon: AppIcons.play, label: 'Resume'),
            const SizedBox(width: AppScale.s6),
            const _GhostPill(icon: AppIcons.forward, label: 'Browse'),
            const Spacer(),
            Icon(
              AppIcons.bookmarks,
              size: AppScale.s14,
              color: theme.accentSoft,
            ),
          ],
        ),
      ],
    ),
  );
}

/// A filled pill in the theme's accent, with the label it can carry.
class _AccentPill extends StatelessWidget {
  const _AccentPill({
    required this.theme,
    required this.icon,
    required this.label,
  });

  final LabTheme theme;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    height: AppScale.s28,
    padding: const EdgeInsets.symmetric(horizontal: AppScale.s10),
    decoration: BoxDecoration(
      color: theme.accent,
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppScale.s14, color: theme.onAccent),
        const SizedBox(width: AppScale.s4),
        Text(
          label,
          style: AppTextStyles.semiBold(
            size: AppFontSize.s11_5,
            color: theme.onAccent,
          ),
        ),
      ],
    ),
  );
}

/// A quiet pill on the glass, for the action that is not the primary one.
class _GhostPill extends StatelessWidget {
  const _GhostPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    height: AppScale.s28,
    padding: const EdgeInsets.symmetric(horizontal: AppScale.s10),
    decoration: BoxDecoration(
      color: ColorManager.fill,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      border: AppBorders.glass,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppScale.s14, color: ColorManager.text),
        const SizedBox(width: AppScale.s4),
        Text(
          label,
          style: AppTextStyles.medium(
            size: AppFontSize.s11_5,
            color: ColorManager.text,
          ),
        ),
      ],
    ),
  );
}

/// The two contrasts that decide whether a theme is usable: the accent
/// against the background, and the label on the accent.
class _Readout extends StatelessWidget {
  const _Readout({required this.lab});

  final DesignLabState lab;

  @override
  Widget build(BuildContext context) {
    final ground = lab.background.color ?? ColorManager.backdrop;
    final theme = lab.theme;
    return Row(
      children: [
        Expanded(
          child: _Metric(
            label: 'Accent / background',
            value: theme.contrastOn(ground),
            wanted: _shapeContrast,
          ),
        ),
        const SizedBox(width: AppScale.s12),
        Expanded(
          child: _Metric(
            label: 'Label / accent',
            value: theme.labelContrast,
            wanted: _textContrast,
          ),
        ),
      ],
    );
  }
}

/// One contrast reading, marked with whether it clears [wanted].
class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.wanted,
  });

  final String label;
  final double value;
  final double wanted;

  @override
  Widget build(BuildContext context) {
    final ok = value >= wanted;
    return Row(
      children: [
        Container(
          width: AppScale.s6,
          height: AppScale.s6,
          decoration: BoxDecoration(
            color: ok ? ColorManager.good : ColorManager.expression,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: AppScale.s4),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.mutedAt(AppFontSize.s11),
          ),
        ),
        Text(
          '${value.toStringAsFixed(1)}:1',
          style: AppTextStyles.readout(
            size: AppFontSize.s11,
            color: ColorManager.text,
          ),
        ),
      ],
    );
  }
}
