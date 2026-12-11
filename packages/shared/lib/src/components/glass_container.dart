import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../motion/motion_settings.dart';
import '../theme/theme_extension.dart';

/// Frosted-glass surface for navigation bars, pop-ups, option menus and
/// players. Falls back to an opaque surface when decorative effects are off
/// (reduced motion / user setting) so text always stays readable.
///
/// Do not use behind long reading text such as the Mushaf.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.shape,
    this.padding = EdgeInsets.zero,
    this.blur = 16,
  });

  final Widget child;
  final ShapeBorder? shape;
  final EdgeInsetsGeometry padding;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final motion = MishkatMotion.of(context);
    final effective = shape ?? RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));

    if (!motion.showDecorations) {
      return DecoratedBox(
        decoration: ShapeDecoration(shape: effective, color: p.surface),
        child: Padding(padding: padding, child: child),
      );
    }

    return ClipPath(
      clipper: ShapeBorderClipper(shape: effective, textDirection: Directionality.of(context)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: effective,
            color: p.surface.withAlpha(214),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
