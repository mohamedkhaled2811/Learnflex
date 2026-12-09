import 'package:flutter/material.dart';

import 'color_manager.dart';
import 'radii_manager.dart';
import 'values_manager.dart';

/// The app's borders and outlines. A widget asks for one by name instead of
/// drawing a `BorderSide` or a shape of its own, so the hairline that separates
/// two rows is the same hairline everywhere, and a change here reaches every
/// screen that draws it.
///
/// A corner radius is not here: `AppRadii` owns those, and a widget pairs one
/// with a named shape below. What this manager owns is the line itself — its
/// colour, its width, and which sides it draws on.
abstract final class AppBorders {
  // Sides

  /// The hairline around a glass surface: a panel, a popup, a field, a menu.
  static const hairline = BorderSide(color: ColorManager.glassBorder);

  /// The hairline when a field has the focus.
  static BorderSide get caret => BorderSide(color: ColorManager.accentSoft);

  /// The quiet outline of a control that would otherwise be only its label: a
  /// checkbox waiting to be ticked, an outlined button.
  static const quiet = BorderSide(color: ColorManager.muted);

  // Borders

  /// Four glass hairlines: the outline of a panel, a popup or a notice.
  static const glass = Border.fromBorderSide(hairline);

  /// The outline around the level pill.
  static const level = Border.fromBorderSide(
    BorderSide(color: ColorManager.levelBorder),
  );

  /// The outline of an empty checkbox.
  static const checkbox = Border.fromBorderSide(quiet);

  /// The ring that marks the video the learner is about to resume.
  static Border get ring => Border.fromBorderSide(
    BorderSide(color: ColorManager.accentSoft, width: AppScale.s2),
  );

  /// The box the focus indicator draws around the focused widget.
  static const focusIndicator = Border.fromBorderSide(
    BorderSide(color: ColorManager.expression, width: AppScale.s2),
  );

  /// The rule above a row of the "coming up" list.
  static const aboveRow = Border(top: BorderSide(color: ColorManager.fillMax));

  /// The rule between two vocabulary rows.
  static const betweenRows = Border(
    bottom: BorderSide(color: ColorManager.glassBorder),
  );

  /// The heavy rule at the start of a quoted line.
  static const quote = BorderDirectional(
    start: BorderSide(color: ColorManager.glassBorder, width: AppScale.s2),
  );

  /// The outline around a word picked in the subtitles. A side that meets the
  /// next picked word is left open, so words picked side by side read as one
  /// box.
  static Border picked({required bool openLeft, required bool openRight}) {
    final side = BorderSide(color: ColorManager.accent, width: AppScale.s2);
    return Border(
      top: side,
      bottom: side,
      left: openLeft ? BorderSide.none : side,
      right: openRight ? BorderSide.none : side,
    );
  }

  /// A one-pixel outline on every side, in [color]. The caller names the
  /// colour, because it is the piece that changes with the state.
  static Border around(Color color) => Border.all(color: color);

  /// A one-pixel side in [color], for the widgets whose own style draws the
  /// rest.
  static BorderSide stroke(Color color) => BorderSide(color: color);

  // Shapes

  /// A pill: the shape of a control whose radius is half its height.
  static const stadium = StadiumBorder();

  /// A disc: the shape of the ink response on a round avatar.
  static const circle = CircleBorder();

  /// A field that draws no outline of its own.
  static const none = InputBorder.none;

  /// The outline of a library card: a folder's panel.
  static const card = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadii.card)),
    side: hairline,
  );

  /// The outline of a menu that hangs under its anchor.
  static const menu = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadii.menu)),
    side: hairline,
  );

  /// The outline of a menu option.
  static const option = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadii.notice)),
  );

  /// The outline of a grade button under the card.
  static const grade = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadii.subtitle)),
    side: hairline,
  );

  /// The outline of a form field, waiting for the focus.
  static const input = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadii.notice)),
    borderSide: hairline,
  );

  /// The outline of a form field under the caret.
  static OutlineInputBorder get inputFocused => OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadii.notice)),
    borderSide: caret,
  );

  /// The outline of a profile tile: the accent at two pixels when it is the
  /// picked one, the glass hairline otherwise.
  static RoundedRectangleBorder tile({required bool selected}) =>
      RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadii.panel)),
        side: selected
            ? BorderSide(color: ColorManager.accent, width: AppScale.s2)
            : hairline,
      );
}
