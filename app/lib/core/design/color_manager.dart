import 'package:flutter/material.dart';

abstract final class ColorManager {
  static const bg = Color(0xFF050608);

  /// The backdrop of the full-screen views: near-black, with an indigo glow at
  /// the top left and a plum one at the bottom right.
  static const backdrop = Color(0xFF07080C);
  static const backdropIndigo = Color(0xFF1B2140);
  static const backdropIndigoFade = Color(0x001B2140);
  static const backdropPlum = Color(0xFF2A1838);
  static const backdropPlumFade = Color(0x002A1838);

  // The library: a darker ground, and the plum glow its hero and thumbnails
  // are lit with.
  static const libraryBase = Color(0xFF07070B);
  static const libraryBaseFade = Color(0x0007070B);
  static const libraryPlum = Color(0xFF5A3A52);
  static const libraryPlumDeep = Color(0xFF24182A);

  /// The hero's left and top shade, over the glow, so its text stays readable.
  static const libraryShade = Color.fromRGBO(7, 7, 11, .94);
  static const libraryShadeSoft = Color.fromRGBO(7, 7, 11, .7);
  static const libraryShadeTop = Color.fromRGBO(7, 7, 11, .6);

  /// Behind a thumbnail's duration, its watched tick, and its hover play.
  static const thumbBadge = Color.fromRGBO(7, 7, 11, .72);
  static const thumbTick = Color.fromRGBO(7, 7, 11, .62);
  static const thumbHover = Color.fromRGBO(7, 7, 11, .28);
  static const thumbBase = Color(0xFF111218);

  /// The sheets stacked behind a folder's frame, nearest first.
  static const folderSheet = Color(0xFF2A2C38);
  static const folderSheetBack = Color(0xFF1C1D26);

  /// The play disc on a hovered thumbnail.
  static const playDisc = Color.fromRGBO(255, 255, 255, .92);

  /// The bar under a watched thumbnail.
  static const watchedBar = Color.fromRGBO(230, 232, 239, .6);

  /// Dark text on a white button.
  static const onWhite = Color(0xFF111218);
  static const whiteHover = Color(0xFFDFE2EC);

  /// Dark text on the expression yellow.
  static const onExpression = Color(0xFF1A1300);

  /// A file name under a video's title.
  static const fileName = Color(0xFF868C9E);

  /// The level's outline, and a hovered thumbnail's.
  static const levelBorder = Color.fromRGBO(255, 255, 255, .3);
  static const thumbOutline = Color.fromRGBO(255, 255, 255, .2);

  /// The picked folder in the folder menu.
  static const accentFill = Color.fromRGBO(88, 101, 242, .35);

  // The fills behind a tag or a status label: the tint a kind or a status is
  // drawn on.
  static final wordTagFill = accentSoft.withValues(alpha: .14);
  static final expressionTagFill = expression.withValues(alpha: .14);
  static final knownStatusFill = good.withValues(alpha: .18);
  static final learningStatusFill = expression.withValues(alpha: .16);

  /// The drop shadow of a lifted thumbnail or an open menu.
  static const liftShadow = Color.fromRGBO(0, 0, 0, .55);

  /// The light text of a menu option.
  static const option = Color(0xFFD4D7E2);

  /// The glow and its fade-out of a video's placeholder frame, by position in
  /// the folder.
  static const framePalette = [
    (Color(0xFF3A4F6B), Color(0xFF151D2B)),
    (Color(0xFF5A3A52), Color(0xFF24182A)),
    (Color(0xFF2F5A4E), Color(0xFF12221D)),
    (Color(0xFF5A3A52), Color(0xFF24182A)),
    (Color(0xFF3D3A6B), Color(0xFF18162B)),
    (Color(0xFF6B2F3A), Color(0xFF2B1218)),
    (Color(0xFF2B4A6B), Color(0xFF101C2B)),
    (Color(0xFF55603A), Color(0xFF1F2414)),
  ];

  static const glass = Color.fromRGBO(22, 24, 32, .62);

  static const glassBorder = Color.fromRGBO(255, 255, 255, .09);

  static const menuSurface = Color(0xFF16181F);

  /// A surface for the popups that sit on the video, where the plain menu
  /// color would read as a hole.
  static const popupSurface = Color(0xF016181F);

  static const text = Color(0xFFE6E8EF);

  static const muted = Color(0xFFA3A8B8);

  /// The brightest text and paint: on an accent fill, on the picture, or as a
  /// drawn knob.
  static const white = Colors.white;

  /// No colour at all: the fill of a control that draws nothing where it sits,
  /// or a surface that keeps the window's own background.
  static const transparent = Colors.transparent;

  static const accent = Color(0xFF5865F2);

  static const accentSoft = Color(0xFF8C95FF);

  static const progress = Color(0xFF66C0F4);

  static const translation = Color(0xFF9FD8FF);

  static const expression = Color(0xFFF0B232);

  /// A word the learner saved, as the timeline marks it.
  static const saved = Color(0xFFFF7AB6);

  static const again = Color(0xFFF2555A); // review grades and the known status

  static const good = Color(0xFF3BA55C);

  /// The foreground of a word the learner has marked known.
  static const known = Color(0xFF6FD391);

  static const error = Colors.redAccent;

  /// The placeholder of a clip that cannot play yet.
  static const clipPlaceholderStart = Color(0xFF1C2238);
  static const clipPlaceholderEnd = Color(0xFF0D0F17);

  // White fills, weakest first: surfaces drawn on top of the glass.
  static const fillFaint = Color.fromRGBO(255, 255, 255, .04);
  static const fillSoft = Color.fromRGBO(255, 255, 255, .05);
  static const fill = Color.fromRGBO(255, 255, 255, .06);
  static const fillStrong = Color.fromRGBO(255, 255, 255, .07);
  static const fillMax = Color.fromRGBO(255, 255, 255, .08);
  static const fillButton = Color.fromRGBO(255, 255, 255, .1);
  static const fillRaised = Color.fromRGBO(255, 255, 255, .14);
  static const fillRaisedHover = Color.fromRGBO(255, 255, 255, .24);

  /// A control button under the pointer.
  static const hoverFill = Color.fromRGBO(255, 255, 255, .12);

  /// The rail a slider or the timeline is drawn on.
  static const track = Color.fromRGBO(255, 255, 255, .16);

  /// The dashed outline of the "Add profile" tile.
  static const dashedBorder = Color.fromRGBO(255, 255, 255, .25);

  // Scrims, lightest first.
  static const scrimSoft = Colors.black38;
  static const scrimOverlay = Colors.black45;
  static const scrimBarrier = Colors.black54;
  static const scrimModal = Colors.black87;

  /// The colors an avatar is picked from, by profile id.
  static const avatarPalette = [
    Color(0xFF5865F2),
    Color(0xFFB4508A),
    Color(0xFF2F8F8A),
    Color(0xFFC77D2E),
    Color(0xFF6E56CF),
    Color(0xFF3B82A0),
  ];
}
