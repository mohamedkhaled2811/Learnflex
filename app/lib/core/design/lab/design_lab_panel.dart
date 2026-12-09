import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/gradient_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/lab/design_lab.dart';
import 'package:learnflex/core/design/lab/lab_color_picker.dart';
import 'package:learnflex/core/design/lab/lab_palettes.dart';
import 'package:learnflex/core/design/lab/lab_preview.dart';
import 'package:learnflex/core/design/lab/lab_surface.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';

/// The panel's width, and the gap between its two columns of theme tiles.
const _panelWidth = AppScale.s420;
const _columnGap = AppScale.s8;

/// The swatch and the name under it in the background picker.
const _swatch = AppScale.s44;
const _swatchName = AppScale.s64;

/// The height of a theme tile, and of the buttons under the panel.
const _tileHeight = AppScale.s44;
const _buttonHeight = AppScale.s34;

/// The theme dot in a tile.
const _themeDot = AppScale.s18;

/// Drops the design lab over a screen: the launcher pill while it is shut,
/// the panel while it is open.
///
/// A temporary tool: nothing here ships. The panel sits on the right, out of
/// the way of the page, and is not modal, so the app behind it stays usable
/// while its background is being changed.
class DesignLabOverlay extends StatelessWidget {
  const DesignLabOverlay({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<DesignLabState>(
    valueListenable: DesignLab.state,
    builder: (context, lab, _) => Stack(
      children: [
        if (lab.open)
          Positioned(
            top: AppScale.s24,
            right: AppScale.s24,
            bottom: AppScale.s24,
            width: _panelWidth,
            child: DesignLabPanel(lab: lab),
          )
        else
          const Positioned(
            right: AppScale.s24,
            bottom: AppScale.s24,
            child: _LabLauncher(),
          ),
      ],
    ),
  );
}

/// The pill that opens the lab.
class _LabLauncher extends StatelessWidget {
  const _LabLauncher();

  @override
  Widget build(BuildContext context) => GlassPanel(
    radius: AppRadii.pill,
    child: TextButton.icon(
      onPressed: DesignLab.open,
      icon: const Icon(AppIcons.tune, size: AppSize.controlIconSmall),
      label: const Text('Design lab'),
      style: TextButton.styleFrom(
        minimumSize: const Size(0, AppSize.controlButton),
        padding: const EdgeInsets.symmetric(horizontal: AppScale.s16),
        foregroundColor: ColorManager.text,
        textStyle: AppTextStyles.medium(size: AppFontSize.s13),
      ),
    ),
  );
}

/// The experiment's controls: the background, the accent theme, and the
/// preview they are judged on.
class DesignLabPanel extends StatelessWidget {
  const DesignLabPanel({super.key, required this.lab});

  final DesignLabState lab;

  @override
  Widget build(BuildContext context) => GlassPanel(
    padding: const EdgeInsets.all(AppScale.s18),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Design Lab',
                      style: AppTextStyles.semiBold(
                        size: AppFontSize.s20,
                        color: ColorManager.white,
                      ),
                    ),
                    const SizedBox(height: AppScale.s2),
                    Text(
                      'Temporary playground — background and accent apply '
                      'live to the app behind the panel.',
                      style: AppTextStyles.mutedAt(AppFontSize.s11_5),
                    ),
                  ],
                ),
              ),
              CtlButton(
                label: 'Close the design lab',
                onPressed: DesignLab.close,
                child: const Icon(
                  AppIcons.close,
                  size: AppSize.controlIconSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppScale.s16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _SectionTitle('Background'),
                  const SizedBox(height: AppScale.s8),
                  _BackgroundPicker(
                    selected: lab.background,
                    accent: lab.theme.accent,
                    custom: lab.customBackground,
                  ),
                  if (lab.background.name == 'Custom') ...[
                    const SizedBox(height: AppScale.s12),
                    LabColorPicker(
                      value: lab.background.color!,
                      onChanged: DesignLab.selectCustomBackground,
                    ),
                  ],
                  const SizedBox(height: AppScale.s18),
                  const _SectionTitle('Accent theme'),
                  const SizedBox(height: AppScale.s8),
                  _ThemePicker(
                    selected: lab.theme,
                    background: lab.background,
                    customAccent: lab.customAccent,
                  ),
                  if (lab.theme.name == 'Custom') ...[
                    const SizedBox(height: AppScale.s12),
                    LabColorPicker(
                      value: lab.theme.accent,
                      onChanged: DesignLab.selectCustomAccent,
                    ),
                  ],
                  const SizedBox(height: AppScale.s18),
                  const _SectionTitle('Live preview'),
                  const SizedBox(height: AppScale.s8),
                  LabPreview(lab: lab),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppScale.s12),
          Row(
            children: [
              _LabButton(
                icon: AppIcons.undo,
                label: 'Reset',
                onPressed: DesignLab.reset,
              ),
              const SizedBox(width: AppScale.s8),
              _LabButton(
                icon: AppIcons.copy,
                label: 'Copy values',
                onPressed: () => _copyValues(context, lab),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// A small uppercase heading over a group of controls.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: AppTextStyles.eyebrow.copyWith(color: ColorManager.muted),
  );
}

/// The gradient and the solid grounds, as swatches to pick between, with the
/// custom colour last.
class _BackgroundPicker extends StatelessWidget {
  const _BackgroundPicker({
    required this.selected,
    required this.accent,
    required this.custom,
  });

  final LabBackground selected;
  final Color accent;

  /// The last custom colour picked, shown on its swatch.
  final Color custom;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppScale.s6,
    runSpacing: AppScale.s8,
    children: [
      for (final option in LabBackgrounds.all)
        _BackgroundSwatch(
          option: option,
          selected: option == selected,
          accent: accent,
        ),
      _BackgroundSwatch(
        option: LabBackground(name: 'Custom', color: selected.color ?? custom),
        selected: selected.name == 'Custom',
        accent: accent,
      ),
    ],
  );
}

/// One background: its colour, or the gradient, with its name under it.
class _BackgroundSwatch extends StatelessWidget {
  const _BackgroundSwatch({
    required this.option,
    required this.selected,
    required this.accent,
  });

  final LabBackground option;
  final bool selected;
  final Color accent;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: option.isGradient
        ? '${option.name} (the app\'s own)'
        : '${option.name} ${hexOf(option.color!)}',
    child: InkWell(
      onTap: () => DesignLab.selectBackground(option),
      borderRadius: BorderRadius.circular(AppRadii.notice),
      child: Padding(
        padding: const EdgeInsets.all(AppScale.s2),
        child: Column(
          children: [
            Container(
              width: _swatch,
              height: _swatch,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: option.color,
                gradient: option.isGradient
                    ? AppGradients.backdropIndigo
                    : null,
                borderRadius: BorderRadius.circular(AppRadii.notice),
                border: AppBorders.around(
                  selected ? accent : ColorManager.glassBorder,
                ),
              ),
              child: option.isGradient
                  ? const LabBackdropPaint(child: SizedBox.expand())
                  : selected
                  ? const Icon(
                      AppIcons.check,
                      size: AppScale.s18,
                      color: ColorManager.white,
                    )
                  : null,
            ),
            const SizedBox(height: AppScale.s4),
            SizedBox(
              width: _swatchName,
              child: Text(
                option.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.medium(
                  size: AppFontSize.s11,
                  color: selected ? ColorManager.white : ColorManager.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The accent themes, two to a row, each with the contrast it reaches on the
/// background currently picked.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker({
    required this.selected,
    required this.background,
    required this.customAccent,
  });

  final LabTheme selected;
  final LabBackground background;

  /// The last custom accent picked, grown into the custom tile's theme.
  final Color customAccent;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = (box.maxWidth - _columnGap) / 2;
      final customTheme = selected.name == 'Custom'
          ? selected
          : labThemeFromAccent(customAccent);
      return Wrap(
        spacing: _columnGap,
        runSpacing: _columnGap,
        children: [
          for (final theme in LabThemes.all)
            SizedBox(
              width: width,
              child: _ThemeTile(
                theme: theme,
                selected: theme == selected,
                background: background,
              ),
            ),
          SizedBox(
            width: width,
            child: _ThemeTile(
              theme: customTheme,
              selected: selected.name == 'Custom',
              background: background,
              onTap: () => DesignLab.selectCustomAccent(selected.accent),
            ),
          ),
        ],
      );
    },
  );
}

/// One theme: its two-tone dot, its name, and its accent's contrast on the
/// picked background.
class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.theme,
    required this.selected,
    required this.background,
    this.onTap,
  });

  final LabTheme theme;
  final bool selected;
  final LabBackground background;

  /// Picks this tile; the custom tile seeds from the theme showing instead.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ground = background.color ?? ColorManager.backdrop;
    final tile = InkWell(
      onTap: onTap ?? () => DesignLab.selectTheme(theme),
      borderRadius: BorderRadius.circular(AppRadii.notice),
      child: Container(
        height: _tileHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppScale.s10),
        decoration: BoxDecoration(
          color: selected ? ColorManager.fillStrong : ColorManager.fillFaint,
          borderRadius: BorderRadius.circular(AppRadii.notice),
          border: AppBorders.around(
            selected ? theme.accent : ColorManager.glassBorder,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: _themeDot,
              height: _themeDot,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [theme.accent, theme.accentSoft],
                ),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppScale.s8),
            Expanded(
              child: Text(
                theme.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.medium(
                  size: AppFontSize.s12_5,
                  color: selected ? ColorManager.white : ColorManager.text,
                ),
              ),
            ),
            Text(
              '${theme.contrastOn(ground).toStringAsFixed(1)}:1',
              style: AppTextStyles.readout(size: AppFontSize.s11),
            ),
          ],
        ),
      ),
    );
    final note = theme.note;
    return note == null ? tile : Tooltip(message: note, child: tile);
  }
}

/// A quiet button in the panel's footer.
class _LabButton extends StatelessWidget {
  const _LabButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    icon: Icon(icon, size: AppScale.s14),
    label: Text(label),
    style: TextButton.styleFrom(
      minimumSize: const Size(0, _buttonHeight),
      padding: const EdgeInsets.symmetric(horizontal: AppScale.s12),
      shape: AppBorders.stadium,
      backgroundColor: ColorManager.fill,
      foregroundColor: ColorManager.text,
      textStyle: AppTextStyles.medium(size: AppFontSize.s12),
    ),
  );
}

/// Writes the current choices out as text, so they can be pasted back.
void _copyValues(BuildContext context, DesignLabState lab) {
  final background = lab.background;
  final theme = lab.theme;
  final lines = [
    'Background: ${background.name} '
        '${hexOf(background.color ?? ColorManager.backdrop)}',
    'Theme: ${theme.name}',
    'accent: ${hexOf(theme.accent)}',
    'accent soft: ${hexOf(theme.accentSoft)}',
    'progress: ${hexOf(theme.progress)}',
    'translation: ${hexOf(theme.translation)}',
    'on accent: ${hexOf(theme.onAccent)}',
  ];
  Clipboard.setData(ClipboardData(text: lines.join('\n')));
  ScaffoldMessenger.of(context)
      .showSnackBar(const SnackBar(content: Text('Design values copied')));
}
