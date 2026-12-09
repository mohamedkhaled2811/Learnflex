import 'package:flutter/material.dart';

/// One background the design lab can paint behind the app: the app's own
/// gradient, or a solid colour to compare it against.
@immutable
class LabBackground {
  const LabBackground({required this.name, this.color});

  /// What the lab calls the option.
  final String name;

  /// The solid colour, or null for the app's gradient.
  final Color? color;

  /// Whether this option is the app's own gradient backdrop.
  bool get isGradient => color == null;
}

/// One accent-led palette the lab draws the app's parts in: the primary
/// action, the lighter tone beside it, the progress rail and the translation,
/// with the label colour the accent fill needs to stay readable.
@immutable
class LabTheme {
  const LabTheme({
    required this.name,
    required this.accent,
    required this.accentSoft,
    required this.progress,
    required this.translation,
    required this.onAccent,
    this.note,
  });

  final String name;

  /// The fill of the primary action, and of the picked option.
  final Color accent;

  /// The lighter tone beside [accent]: an eyebrow, a highlight, a dot.
  final Color accentSoft;

  /// The filled part of a progress rail or a timeline.
  final Color progress;

  /// A translation shown under the line it translates.
  final Color translation;

  /// The label drawn on the [accent] fill, picked for contrast.
  final Color onAccent;

  /// What the palette gives up, or what it is close to, in a line.
  final String? note;

  /// How far [accent] stands out from [background], as WCAG contrast.
  double contrastOn(Color background) => contrastRatio(accent, background);

  /// How far a label on the accent fill can be read, as WCAG contrast.
  double get labelContrast => contrastRatio(onAccent, accent);
}

/// WCAG 2 contrast between two opaque colours, from 1 (none) to 21 (black on
/// white). A control's own shape wants 3, text wants 4.5.
double contrastRatio(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  final light = first > second ? first : second;
  final dark = first > second ? second : first;
  return (light + .05) / (dark + .05);
}

/// [color] as `#RRGGBB`, so a choice can be read off the panel and repeated.
String hexOf(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// A theme grown from one accent colour: the soft tone, the progress rail
/// and the translation are the accent at other lightnesses, and the label is
/// whichever of white or black reads better on it.
LabTheme labThemeFromAccent(Color accent) {
  final hsl = HSLColor.fromColor(accent);
  Color at(double lightness, [double? saturation]) => hsl
      .withLightness(lightness.clamp(0.0, 1.0))
      .withSaturation((saturation ?? hsl.saturation).clamp(0.0, 1.0))
      .toColor();
  const white = Color(0xFFFFFFFF);
  const black = Color(0xFF000000);
  return LabTheme(
    name: 'Custom',
    accent: accent,
    accentSoft: at(hsl.lightness + .28),
    progress: at(.68),
    translation: at(.86, hsl.saturation * .7),
    onAccent: contrastRatio(white, accent) >= contrastRatio(black, accent)
        ? white
        : black,
  );
}

/// The backgrounds the lab offers beside the app's gradient.
///
/// Every one is a near-black, because the video and the white subtitle text
/// are the picture and the interface is only their frame. They differ in hue
/// and in how far the black is lifted, which is what changes how the glass
/// panels read: the warmer and greener ones quiet the plum glow's character,
/// the lifted ones make the glass edges softer.
abstract final class LabBackgrounds {
  /// The app's own indigo-and-plum gradient, the one being compared against.
  static const gradient = LabBackground(name: 'Gradient');

  /// Pure black: a letterbox bar and the ground are the same colour.
  static const black = LabBackground(name: 'Black', color: Color(0xFF000000));

  /// The chosen ground: near-black, the scaffold colour itself.
  static const onyx = LabBackground(name: 'Onyx', color: Color(0xFF050608));

  /// The closest solid to the gradient: a neutral blue-black.
  static const ink = LabBackground(name: 'Ink', color: Color(0xFF0A0C12));

  /// A deep navy: cinematic, and a hair bluer than [ink].
  static const midnight = LabBackground(
    name: 'Midnight',
    color: Color(0xFF0B1020),
  );

  /// A lifted blue-grey: the most "desk" of the set.
  static const slate = LabBackground(name: 'Slate', color: Color(0xFF10141C));

  /// A pure neutral grey-black, with no hue to fight the video.
  static const graphite = LabBackground(
    name: 'Graphite',
    color: Color(0xFF0E0E10),
  );

  /// Keeps the plum the gradient glows with, as a flat ground.
  static const plum = LabBackground(name: 'Plum', color: Color(0xFF150F1A));

  /// A warm brown-black: the cosiest for long reading sessions.
  static const espresso = LabBackground(
    name: 'Espresso',
    color: Color(0xFF151009),
  );

  /// A green-black: calm, and the furthest from the current palette.
  static const forest = LabBackground(name: 'Forest', color: Color(0xFF0B1310));

  /// The most lifted neutral: airy, at the cost of some depth.
  static const charcoal = LabBackground(
    name: 'Charcoal',
    color: Color(0xFF17181D),
  );

  static const all = [
    gradient,
    black,
    onyx,
    ink,
    midnight,
    slate,
    graphite,
    plum,
    espresso,
    forest,
    charcoal,
  ];
}

/// The accent-led themes the lab offers.
///
/// Each keeps the app's semantic colours (the expression yellow, the saved
/// pink, the known green) and moves only the accent family around them: the
/// accent, its soft tone, the progress rail and the translation. [LabTheme]
/// carries the label colour each accent needs, because a light accent wants
/// dark text on it and a saturated one wants white.
abstract final class LabThemes {
  /// The palette the app ships with.
  static const indigo = LabTheme(
    name: 'Indigo',
    accent: Color(0xFF5865F2),
    accentSoft: Color(0xFF8C95FF),
    progress: Color(0xFF66C0F4),
    translation: Color(0xFF9FD8FF),
    onAccent: Color(0xFFFFFFFF),
    note: 'The shipped palette: indigo action, sky progress.',
  );

  /// The classic learning-app blue.
  static const ocean = LabTheme(
    name: 'Ocean',
    accent: Color(0xFF2F80ED),
    accentSoft: Color(0xFF7FB7FF),
    progress: Color(0xFF56CCF2),
    translation: Color(0xFFA8E1FF),
    onAccent: Color(0xFF071019),
    note: 'Trustworthy and calm; dark labels keep it readable.',
  );

  /// A bright, fresh cyan.
  static const sky = LabTheme(
    name: 'Sky',
    accent: Color(0xFF0EA5E9),
    accentSoft: Color(0xFF7DD3FC),
    progress: Color(0xFF38BDF8),
    translation: Color(0xFFBAE6FD),
    onAccent: Color(0xFF06121A),
    note: 'Fresh and light; nearly the progress rail already in use.',
  );

  /// Cool and distinctive.
  static const teal = LabTheme(
    name: 'Teal',
    accent: Color(0xFF14B8A6),
    accentSoft: Color(0xFF6FD9D0),
    progress: Color(0xFF2DD4BF),
    translation: Color(0xFFA7F0EA),
    onAccent: Color(0xFF041412),
    note: 'Between the blue and the known-word green.',
  );

  /// Growth, as a colour.
  static const emerald = LabTheme(
    name: 'Emerald',
    accent: Color(0xFF10B981),
    accentSoft: Color(0xFF6EE7B7),
    progress: Color(0xFF34D399),
    translation: Color(0xFFA7F3D0),
    onAccent: Color(0xFF041410),
    note: 'Reads as growth; sits closest to the known-word green.',
  );

  /// The nearest neighbour of the current indigo.
  static const violet = LabTheme(
    name: 'Violet',
    accent: Color(0xFF6F25ED),
    accentSoft: Color(0xFFC6A9F8),
    progress: Color(0xFF9B68F3),
    translation: Color(0xFFD6C6F0),
    onAccent: Color(0xFFFFFFFF),
    note: 'Chosen: deep violet.',
  );

  /// Energetic, and careful with the saved pink.
  static const rose = LabTheme(
    name: 'Rose',
    accent: Color(0xFFE11D48),
    accentSoft: Color(0xFFFF8FA8),
    progress: Color(0xFFFB7185),
    translation: Color(0xFFFFC2CE),
    onAccent: Color(0xFFFFFFFF),
    note: 'Energetic; sits near the saved-word pink.',
  );

  /// Cinematic warmth.
  static const ember = LabTheme(
    name: 'Ember',
    accent: Color(0xFFF97316),
    accentSoft: Color(0xFFFFB088),
    progress: Color(0xFFFB923C),
    translation: Color(0xFFFFD6B8),
    onAccent: Color(0xFF1A0B00),
    note: 'Warm and cinematic; nearest to the expression yellow.',
  );

  /// Quiet, so the video carries the colour.
  static const steel = LabTheme(
    name: 'Steel',
    accent: Color(0xFF94A3B8),
    accentSoft: Color(0xFFC7D2E0),
    progress: Color(0xFF7FA8C9),
    translation: Color(0xFFC5DCF0),
    onAccent: Color(0xFF0B0D13),
    note: 'Quiet and neutral; lets the video carry all the colour.',
  );

  static const all = [
    indigo,
    ocean,
    sky,
    teal,
    emerald,
    violet,
    rose,
    ember,
    steel,
  ];
}
