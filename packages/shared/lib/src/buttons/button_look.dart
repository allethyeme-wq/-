import 'package:flutter/material.dart';

import '../theme/theme_spec.dart';

/// Builds the outline shape of a theme's button template.
ShapeBorder mishkatButtonShape(ButtonTemplateSpec b, {Color? borderColor, double? borderWidth}) {
  final width = borderWidth ?? b.borderWidth;
  final side = width > 0 ? BorderSide(color: borderColor ?? Colors.transparent, width: width) : BorderSide.none;
  switch (b.shape) {
    case ButtonShapeKind.rounded:
      return RoundedRectangleBorder(borderRadius: BorderRadius.circular(b.radius), side: side);
    case ButtonShapeKind.stadium:
      return StadiumBorder(side: side);
    case ButtonShapeKind.bevel:
      return BeveledRectangleBorder(borderRadius: BorderRadius.circular(b.radius), side: side);
    case ButtonShapeKind.arch:
      return RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(b.radius * 1.5),
          bottom: Radius.circular(b.radius * 0.4),
        ),
        side: side,
      );
    case ButtonShapeKind.continuous:
      return ContinuousRectangleBorder(borderRadius: BorderRadius.circular(b.radius), side: side);
  }
}

/// Fill colour of a tonal button: primary at ~14% over the surface.
Color tonalFill(MishkatPalette p) => Color.alphaBlend(p.primary.withAlpha(36), p.surface);

/// Text / icon colour used on top of the button fill.
Color buttonForeground(MishkatThemeSpec spec) {
  switch (spec.button.fill) {
    case ButtonFill.solid:
    case ButtonFill.gradient:
      return spec.palette.onPrimary;
    case ButtonFill.outlined:
    case ButtonFill.tonal:
      return spec.palette.primary;
  }
}

/// Decoration of a button for the active theme.
///
/// [effects] switches the decorative glow on/off (off with reduced motion or
/// when the user disables decorative effects).
ShapeDecoration buttonDecoration(
  MishkatThemeSpec spec, {
  required bool effects,
  bool enabled = true,
}) {
  final b = spec.button;
  final p = spec.palette;
  final isOutlined = b.fill == ButtonFill.outlined;
  final shape = mishkatButtonShape(
    b,
    borderColor: isOutlined ? p.primary : p.outline,
    borderWidth: isOutlined ? (b.borderWidth > 0 ? b.borderWidth : 1.0) : b.borderWidth,
  );

  Color? color;
  Gradient? gradient;
  switch (b.fill) {
    case ButtonFill.solid:
      color = p.primary;
    case ButtonFill.gradient:
      gradient = LinearGradient(colors: <Color>[p.primary, p.primaryEnd]);
    case ButtonFill.outlined:
      color = Colors.transparent;
    case ButtonFill.tonal:
      color = tonalFill(p);
  }

  final shadows = <BoxShadow>[
    if (b.elevation > 0)
      BoxShadow(
        color: Colors.black.withAlpha(46),
        blurRadius: b.elevation * 4,
        offset: Offset(0, b.elevation * 1.5),
      ),
    if (effects && b.glow > 0)
      BoxShadow(color: p.primary.withAlpha((b.glow * 110).round()), blurRadius: 18),
  ];

  final decoration = ShapeDecoration(
    shape: shape,
    color: color,
    gradient: gradient,
    shadows: enabled ? shadows : const <BoxShadow>[],
  );
  return decoration;
}
