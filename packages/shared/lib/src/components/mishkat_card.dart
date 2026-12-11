import 'package:flutter/material.dart';

import '../generated/motion_tokens.g.dart';
import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';

/// Unified content card (adhkar, poems, names of Allah, lessons, favourites,
/// Quran-sharing content). Gives a light press response and adapts to the
/// active theme.
class MishkatCard extends StatefulWidget {
  const MishkatCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final String? semanticLabel;

  @override
  State<MishkatCard> createState() => _MishkatCardState();
}

class _MishkatCardState extends State<MishkatCard> {
  bool _down = false;

  void _setDown(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final spec = context.mishkat;
    final p = spec.palette;
    final motion = MishkatMotion.of(context);
    final double radius = spec.button.radius < 12 ? 12.0 : (spec.button.radius > 24 ? 24.0 : spec.button.radius);

    final card = AnimatedScale(
      scale: _down ? 0.98 : 1.0,
      duration: motion.micro,
      curve: kCurveStandard,
      child: Container(
        padding: widget.padding,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: p.outline),
        ),
        child: widget.child,
      ),
    );

    if (widget.onTap == null) return card;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setDown(true),
        onTapUp: (_) => _setDown(false),
        onTapCancel: () => _setDown(false),
        onTap: widget.onTap,
        child: card,
      ),
    );
  }
}
