import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';

/// Frosted panel: blur behind, dark translucent fill, hairline border.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = AppRadii.panel,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: ColorManager.glassBlurSigma,
          sigmaY: ColorManager.glassBlurSigma,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ColorManager.glass,
            borderRadius: shape,
            border: Border.all(color: ColorManager.glassBorder),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Round 44 px control button. Keeps full color when it has no handler yet.
class CtlButton extends StatelessWidget {
  const CtlButton({
    super.key,
    required this.label,
    required this.child,
    this.onPressed,
    this.background,
  });

  final String label;
  final Widget child;
  final VoidCallback? onPressed;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      onPressed: onPressed ?? () {},
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppSize.controlButton),
        foregroundColor: ColorManager.text,
        backgroundColor: background,
        hoverColor: ColorManager.hoverFill,
      ),
      icon: child,
    );
  }
}

/// Behind the full-screen views (vocabulary, review, profiles): deep blue at the top left,
/// plum at the bottom right, as in the Phase 3 mockups.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: ColorManager.backdrop),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-0.6, -1.2),
          radius: 1.2,
          colors: [
            ColorManager.backdropIndigo,
            ColorManager.backdropIndigoFade,
          ],
          stops: [0, .6],
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(1.2, 1.4),
            radius: 1.0,
            colors: [ColorManager.backdropPlum, ColorManager.backdropPlumFade],
            stops: [0, .55],
          ),
        ),
        child: child,
      ),
    ),
  );
}

/// 40 px pill button: accent ("Review 18 due", "Create profile") or ghost ("Cancel").
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.ghost = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool ghost;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(0, AppScale.s40),
      padding: const EdgeInsets.symmetric(horizontal: AppScale.s18),
      shape: const StadiumBorder(),
      backgroundColor: ghost ? ColorManager.fillStrong : ColorManager.accent,
      foregroundColor: ghost ? ColorManager.text : ColorManager.white,
      disabledBackgroundColor: ColorManager.fillSoft,
      disabledForegroundColor: ColorManager.muted,
      textStyle: const TextStyle(
        fontFamily: FontConstants.primary,
        fontSize: AppFontSize.s14_5,
        fontWeight: FontWeight.w600,
      ),
    ),
    child: Text(label),
  );
}

/// 32 px filter pill; accent when on. Without [onTap] it is only the face (a menu wraps it).
class FilterPill extends StatelessWidget {
  const FilterPill(
    this.label, {
    super.key,
    this.on = false,
    this.onTap,
    this.height = AppScale.s32,
    this.menu = false,
  });

  final String label;
  final bool on;
  final VoidCallback? onTap;
  final double height;
  final bool menu; // opens a list of choices: shows a chevron

  @override
  Widget build(BuildContext context) {
    final color = on ? ColorManager.white : ColorManager.muted;
    // Sized to its label: a Wrap would otherwise stretch it to the full row.
    final face = Container(
      height: height,
      padding: EdgeInsets.only(
        left: AppScale.s14,
        right: menu ? AppScale.s10 : AppScale.s14,
      ),
      decoration: BoxDecoration(
        color: on ? ColorManager.accent : ColorManager.fill,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: AppFontSize.s13_5,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
          if (menu) ...[
            const SizedBox(width: AppScale.s2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: AppScale.s18,
              color: color,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return face;
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: face,
      ),
    );
  }
}

/// 34 px action pill on a row ("▶ Play clip", "✓ Mark known"); [primary] is the accent one.
class ActionPill extends StatelessWidget {
  const ActionPill({
    super.key,
    this.icon,
    this.label,
    required this.onPressed,
    this.primary = false,
    this.tooltip,
  });

  final IconData? icon;
  final String? label;
  final VoidCallback? onPressed;
  final bool primary;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = Opacity(
      opacity: onPressed == null ? AppOpacity.disabled : 1,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, AppScale.s34),
          padding: const EdgeInsets.symmetric(horizontal: AppScale.s12),
          shape: const StadiumBorder(),
          backgroundColor: primary ? ColorManager.accent : ColorManager.fill,
          foregroundColor: primary ? ColorManager.white : ColorManager.text,
          disabledForegroundColor: primary
              ? ColorManager.white
              : ColorManager.text,
          disabledBackgroundColor: primary
              ? ColorManager.accent
              : ColorManager.fill,
          textStyle: const TextStyle(
            fontFamily: FontConstants.primary,
            fontSize: AppFontSize.s13,
            fontWeight: FontWeight.w500,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, size: AppScale.s16),
            if (icon != null && label != null)
              const SizedBox(width: AppScale.s6),
            if (label != null) Text(label!),
          ],
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Small uppercase tag: a card's type or a word's status.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.color, required this.fill});

  final String text;
  final Color color;
  final Color fill;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppScale.s9,
      vertical: AppScale.s2,
    ),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: AppFontSize.s11,
        fontWeight: FontWeight.w600,
        letterSpacing: AppLetterSpacing.tag,
        color: color,
      ),
    ),
  );
}

/// Uppercase, spaced, accent-soft label above a section ("REVIEW · 3 OF 18").
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: const TextStyle(
      fontSize: AppFontSize.s12,
      fontWeight: FontWeight.w600,
      letterSpacing: AppLetterSpacing.eyebrow,
      color: ColorManager.accentSoft,
    ),
  );
}
