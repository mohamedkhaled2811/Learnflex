import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The volume control is a bar, and not a Material `Slider`.
///
/// A `Slider` keeps its value indicator in an `OverlayPortal`, and in the pushed
/// player route that portal serializes a semantics node that no node claims as
/// a child. The accessibility bridge rejects such an update and then stops
/// updating for the rest of the session, so the app looks and behaves perfectly
/// while a screen reader goes on announcing the screen before this one
/// (flutter/flutter#190357). Nothing the app runs can observe that, so it is
/// held here instead.
void main() {
  test('the control bar builds no slider', () {
    final at = [
      for (final (number, line) in File('lib/glass.dart').readAsLinesSync().indexed)
        if (RegExp(r'\bSlider\b\s*[.(]|\bSliderTheme\b').hasMatch(line))
          '${number + 1}',
    ];

    expect(
      at,
      isEmpty,
      reason:
          'lib/glass.dart:${at.join(', lib/glass.dart:')} builds a Slider, and the player is a '
          'pushed route. Draw a bar and give it Semantics(slider: true, onIncrease:, onDecrease:) '
          'the way _Volume does.',
    );
  });
}