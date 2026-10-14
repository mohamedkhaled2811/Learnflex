import 'package:flutter/material.dart';

import 'values_manager.dart';

abstract final class ColorManager {
  static const bg = Color(0xFF050608);

  /// The backdrop of the full-screen views: near-black, with an indigo glow at
  /// the top left and a plum one at the bottom right.
  static const backdrop = Color(0xFF07080C);
  static const backdropIndigo = Color(0xFF1B2140);
  static const backdropIndigoFade = Color(0x001B2140);
  static const backdropPlum = Color(0xFF2A1838);
  static const backdropPlumFade = Color(0x002A1838);

  static const glass = Color.fromRGBO(22, 24, 32, .62);

  static const glassBorder = Color.fromRGBO(255, 255, 255, .09);

  static const glassBlurSigma = AppScale.s22;

  static const menuSurface = Color(0xFF16181F);

  /// A surface for the popups that sit on the video, where the plain menu
  /// color would read as a hole.
  static const popupSurface = Color(0xF016181F);

  static const text = Color(0xFFE6E8EF);

  static const muted = Color(0xFFA3A8B8);

  /// The brightest text and paint: on an accent fill, on the picture, or as a
  /// drawn knob.
  static const white = Colors.white;

  static const accent = Color(0xFF5865F2);

  static const accentSoft = Color(0xFF8C95FF);

  static const progress = Color(0xFF66C0F4);

  static const translation = Color(0xFF9FD8FF);

  static const expression = Color(0xFFF0B232);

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
