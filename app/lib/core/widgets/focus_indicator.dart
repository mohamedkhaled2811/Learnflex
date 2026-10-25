import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';

/// A developer overlay that boxes the widget holding the keyboard focus and
/// names it, with its nearest public ancestors, in the corner.
///
/// Off unless the app is run with `--dart-define=FOCUS_INDICATOR=true`.
class FocusIndicator extends StatefulWidget {
  const FocusIndicator({super.key, required this.child});

  /// Whether the app was built with the indicator on.
  static const enabled = bool.fromEnvironment('FOCUS_INDICATOR');

  final Widget child;

  @override
  State<FocusIndicator> createState() => _FocusIndicatorState();
}

class _FocusIndicatorState extends State<FocusIndicator> {
  /// How many ancestor widgets the label names.
  static const _chainLength = 8;
  static const _separator = ' ‹ ';

  Rect? _rect;
  String _label = '';

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
    _onFocus();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    super.dispose();
  }

  /// Reads the focused node after the frame that lays it out.
  // ponytail: re-read on focus changes only, so the box goes stale when the
  // focused widget scrolls or moves; re-read every frame if that gets in the way.
  void _onFocus() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final node = FocusManager.instance.primaryFocus;
    final box = node?.context?.findRenderObject();
    setState(() {
      _rect = box is RenderBox && box.attached && box.hasSize
          ? node!.rect
          : null;
      _label = node == null ? '' : _describe(node);
    });
  });

  /// The node itself, then the public widgets it sits in, nearest first.
  static String _describe(FocusNode node) {
    final names = <String>[];
    node.context?.visitAncestorElements((e) {
      final name = e.widget.runtimeType.toString();
      if (!name.startsWith('_') && (names.isEmpty || names.last != name)) {
        names.add(name);
      }
      return names.length < _chainLength;
    });
    return [
      node.debugLabel ?? describeIdentity(node),
      ...names,
    ].join(_separator);
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (_rect case final rect?)
        Positioned.fromRect(
          rect: rect,
          child: const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(border: AppBorders.focusIndicator),
            ),
          ),
        ),
      PositionedDirectional(
        start: AppScale.s8,
        bottom: AppScale.s8,
        child: IgnorePointer(
          child: Material(
            color: ColorManager.menuSurface,
            child: Padding(
              padding: const EdgeInsets.all(AppScale.s8),
              child: Text(
                _label,
                style: AppTextStyles.mono.copyWith(
                  color: ColorManager.expression,
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
