import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';

import 'lab_palettes.dart';

/// The lab's choices: the background the app is painted on, the theme the
/// preview is drawn in, the last custom colours picked for each, and whether
/// the panel is open.
@immutable
class DesignLabState {
  const DesignLabState({
    this.background = LabBackgrounds.gradient,
    this.theme = LabThemes.violet,
    this.customBackground = const Color(0xFF0A0C12),
    this.customAccent = const Color(0xFF7C3AED),
    this.open = false,
  });

  final LabBackground background;
  final LabTheme theme;

  /// The last custom background picked, shown on its swatch.
  final Color customBackground;

  /// The last custom accent picked, grown into a theme when its tile is used.
  final Color customAccent;

  final bool open;

  DesignLabState copyWith({
    LabBackground? background,
    LabTheme? theme,
    Color? customBackground,
    Color? customAccent,
    bool? open,
  }) => DesignLabState(
    background: background ?? this.background,
    theme: theme ?? this.theme,
    customBackground: customBackground ?? this.customBackground,
    customAccent: customAccent ?? this.customAccent,
    open: open ?? this.open,
  );
}

/// The design lab's state, shared by the panel and by the surfaces it
/// repaints, so a pick in the panel reaches the app behind it at once.
///
/// A temporary experiment: nothing here ships.
abstract final class DesignLab {
  /// The one state every listener reads.
  static final state = ValueNotifier(const DesignLabState());

  static DesignLabState get current => state.value;

  static void selectBackground(LabBackground background) =>
      state.value = state.value.copyWith(background: background);

  static void selectTheme(LabTheme theme) {
    _reseat(theme);
    state.value = state.value.copyWith(theme: theme);
  }

  /// Picks a custom background colour.
  static void selectCustomBackground(Color color) =>
      state.value = state.value.copyWith(
        background: LabBackground(name: 'Custom', color: color),
        customBackground: color,
      );

  /// Picks a custom accent colour. While the colour stands where the last
  /// pick left it, the tones beside it stand too; once it moves, they are
  /// grown from it.
  static void selectCustomAccent(Color accent) {
    final current = state.value;
    final theme =
        accent == current.theme.accent && current.theme.name != 'Custom'
        ? LabTheme(
            name: 'Custom',
            accent: accent,
            accentSoft: current.theme.accentSoft,
            progress: current.theme.progress,
            translation: current.theme.translation,
            onAccent: current.theme.onAccent,
          )
        : labThemeFromAccent(accent);
    _reseat(theme);
    state.value = current.copyWith(theme: theme, customAccent: accent);
  }

  static void open() => state.value = state.value.copyWith(open: true);

  static void close() => state.value = state.value.copyWith(open: false);

  /// Back to the app's own background and theme, with the panel left open.
  static void reset() {
    _reseat(LabThemes.violet);
    state.value = DesignLabState(open: state.value.open);
  }

  /// Reseats the app's accent family on [theme]: the tokens are variables
  /// while the lab exists, and a rebuild — the library's, at once — reads
  /// them fresh.
  static void _reseat(LabTheme theme) {
    ColorManager.accent = theme.accent;
    ColorManager.accentSoft = theme.accentSoft;
    ColorManager.progress = theme.progress;
    ColorManager.translation = theme.translation;
  }
}
