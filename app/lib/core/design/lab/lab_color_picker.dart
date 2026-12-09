import 'package:flutter/material.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/lab/lab_palettes.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';

/// The bars' track height and their thumb's width.
const _barHeight = AppScale.s14;
const _thumb = AppScale.s18;

/// One colour, adjustable: hue, saturation and value bars over a hex field,
/// applying as it moves. [value] is the colour it starts from and follows.
class LabColorPicker extends StatefulWidget {
  const LabColorPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  /// The colour shown, and the one a change of it starts from.
  final Color value;

  /// Called with each new colour while the bars move.
  final ValueChanged<Color> onChanged;

  @override
  State<LabColorPicker> createState() => _LabColorPickerState();
}

class _LabColorPickerState extends State<LabColorPicker> {
  late HSVColor _hsv;
  late final TextEditingController _hex = TextEditingController();
  final _hexFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.value);
    _hex.text = hexOf(widget.value);
  }

  @override
  void didUpdateWidget(LabColorPicker old) {
    super.didUpdateWidget(old);
    if (widget.value == _hsv.toColor()) return;
    _hsv = HSVColor.fromColor(widget.value);
    if (!_hexFocus.hasFocus) _hex.text = hexOf(widget.value);
  }

  @override
  void dispose() {
    _hex.dispose();
    _hexFocus.dispose();
    super.dispose();
  }

  void _apply(HSVColor hsv) {
    setState(() => _hsv = hsv);
    if (!_hexFocus.hasFocus) _hex.text = hexOf(hsv.toColor());
    widget.onChanged(hsv.toColor());
  }

  void _submitHex(String raw) {
    var text = raw.trim().replaceFirst('#', '');
    if (text.length == 3) {
      text = text.split('').map((c) => '$c$c').join();
    }
    final parsed = text.length == 6 ? int.tryParse(text, radix: 16) : null;
    if (parsed == null) {
      _hex.text = hexOf(_hsv.toColor());
      return;
    }
    _apply(HSVColor.fromColor(Color(0xFF000000 | parsed)));
  }

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Bar(
          label: 'Hue',
          fraction: _hsv.hue / 360,
          colors: const [
            Color(0xFFFF0000),
            Color(0xFFFFFF00),
            Color(0xFF00FF00),
            Color(0xFF00FFFF),
            Color(0xFF0000FF),
            Color(0xFFFF00FF),
            Color(0xFFFF0000),
          ],
          onChanged: (f) => _apply(_hsv.withHue(f * 360)),
        ),
        const SizedBox(height: AppScale.s8),
        _Bar(
          label: 'Saturation',
          fraction: _hsv.saturation,
          colors: [
            _hsv.withSaturation(0).toColor(),
            _hsv.withSaturation(1).toColor(),
          ],
          onChanged: (f) => _apply(_hsv.withSaturation(f)),
        ),
        const SizedBox(height: AppScale.s8),
        _Bar(
          label: 'Value',
          fraction: _hsv.value,
          colors: [const Color(0xFF000000), _hsv.withValue(1).toColor()],
          onChanged: (f) => _apply(_hsv.withValue(f)),
        ),
        const SizedBox(height: AppScale.s10),
        Row(
          children: [
            Container(
              width: AppScale.s40,
              height: AppScale.s40,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(AppRadii.notice),
                border: AppBorders.around(ColorManager.glassBorder),
              ),
            ),
            const SizedBox(width: AppScale.s10),
            Expanded(
              child: TextField(
                controller: _hex,
                focusNode: _hexFocus,
                style: AppTextStyles.mono,
                decoration: const InputDecoration(labelText: 'Hex'),
                onSubmitted: _submitHex,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// One draggable bar: its gradient, a thumb at [fraction], and its reading.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.fraction,
    required this.colors,
    required this.onChanged,
  });

  final String label;
  final double fraction;
  final List<Color> colors;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(label, style: AppTextStyles.mutedAt(AppFontSize.s11)),
          const Spacer(),
          Text(
            '${(fraction * 100).round()}%',
            style: AppTextStyles.readout(size: AppFontSize.s11),
          ),
        ],
      ),
      const SizedBox(height: AppScale.s4),
      LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          void seek(Offset local) =>
              onChanged((local.dx / width).clamp(0.0, 1.0));
          return Semantics(
            label: label,
            value: '${(fraction * 100).round()}%',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => seek(d.localPosition),
              onHorizontalDragUpdate: (d) => seek(d.localPosition),
              child: SizedBox(
                height: _thumb,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: (_thumb - _barHeight) / 2,
                      child: Container(
                        height: _barHeight,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: colors),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          border: AppBorders.around(ColorManager.glassBorder),
                        ),
                      ),
                    ),
                    Positioned(
                      left: (fraction * width - _thumb / 2).clamp(
                        0.0,
                        width - _thumb,
                      ),
                      top: 0,
                      child: Container(
                        width: _thumb,
                        height: _thumb,
                        decoration: BoxDecoration(
                          color: ColorManager.white,
                          shape: BoxShape.circle,
                          border: AppBorders.around(ColorManager.scrimOverlay),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ],
  );
}
