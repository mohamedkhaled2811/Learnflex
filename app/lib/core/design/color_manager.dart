import 'package:flutter/material.dart';

import 'values_manager.dart';

abstract final class ColorManager {
  static const bg = Color(0xFF050608);

  static const glass = Color.fromRGBO(22, 24, 32, .62);

  static const glassBorder = Color.fromRGBO(255, 255, 255, .09);

  static const glassBlurSigma = AppScale.s22;

  static const menuSurface = Color(0xFF16181F);

  static const text = Color(0xFFE6E8EF);

  static const muted = Color(0xFFA3A8B8);

  static const accent = Color(0xFF5865F2);

  static const accentSoft = Color(0xFF8C95FF);

  static const progress = Color(0xFF66C0F4);

  static const translation = Color(0xFF9FD8FF);

  static const expression = Color(0xFFF0B232);

  static const again = Color(0xFFF2555A); // review grades and the known status

  static const good = Color(0xFF3BA55C);

  static const error = Colors.redAccent;

  static const scrimBarrier = Colors.black54;
}
