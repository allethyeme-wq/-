import 'package:flutter/material.dart';

import '../generated/icon_registry.g.dart';
import '../generated/motion_tokens.g.dart';
import '../icons/mishkat_icon.dart';
import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';

/// Slider with a light elastic feel (volume, natural sounds level, repeat
/// count). The current value is always shown as text, never only by motion.
class ElasticSlider extends StatefulWidget {
  const ElasticSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.icon,
    this.valueText,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final String label;
  final double min;
  final double max;
  final int? divisions;
  final MishkatIconId? icon;

  /// Text for the current value; defaults to a percentage of the range.
  final String? valueText;

  @override
  State<ElasticSlider> createState() => _ElasticSliderState();
}

class _ElasticSliderState extends State<ElasticSlider> {
  bool _dragging = false;

  String get _text {
    if (widget.valueText != null) return widget.valueText!;
    final span = widget.max - widget.min;
    final pct = span == 0 ? 0 : ((widget.value - widget.min) / span * 100).round();
    return '$pct%';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final motion = MishkatMotion.of(context);

    return Semantics(
      label: widget.label,
      value: _text,
      child: Row(
        children: <Widget>[
          if (widget.icon != null) ...<Widget>[
            MishkatIcon(widget.icon!, color: p.textSecondary),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: AnimatedScale(
              scale: _dragging ? 1.03 : 1.0,
              duration: motion.micro,
              curve: kCurveSettle,
              child: Slider(
                value: widget.value.clamp(widget.min, widget.max).toDouble(),
                min: widget.min,
                max: widget.max,
                divisions: widget.divisions,
                activeColor: p.primary,
                inactiveColor: p.outline,
                onChangeStart: (_) => setState(() => _dragging = true),
                onChangeEnd: (_) => setState(() => _dragging = false),
                onChanged: widget.onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              _text,
              textAlign: TextAlign.end,
              style: TextStyle(color: p.textPrimary, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
