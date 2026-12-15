import 'package:flutter/material.dart';

import '../theme/theme_spec.dart';

/// Builds the outline shape of a theme's button template.
OutlinedBorder mishkatButtonShape(ButtonTemplateSpec b, {Color? borderColor, double? borderWidth}) {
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

/// Larger-radius variant of the button template used for cards and tiles, so an occasion's
/// silhouette (pill, bevel, arch, continuous curve) carries from its buttons to its surfaces.
OutlinedBorder mishkatSurfaceShape(ButtonTemplateSpec b, {Color? borderColor, double borderWidth = 1}) {
  final side = borderWidth > 0 ? BorderSide(color: borderColor ?? Colors.transparent, width: borderWidth) : BorderSide.none;
  switch (b.shape) {
    case ButtonShapeKind.rounded:
      return RoundedRectangleBorder(borderRadius: BorderRadius.circular(b.radius < 14 ? 16 : b.radius * 1.4), side: side);
    case ButtonShapeKind.stadium:
      return RoundedRectangleBorder(borderRadius: BorderRadius.circular(34), side: side);
    case ButtonShapeKind.bevel:
      return BeveledRectangleBorder(borderRadius: BorderRadius.circular(18), side: side);
    case ButtonShapeKind.arch:
      return RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(40), bottom: Radius.circular(12)), side: side);
    case ButtonShapeKind.continuous:
      return ContinuousRectangleBorder(borderRadius: BorderRadius.circular(46), side: side);
  }
}

/// Press feel of a template: soft pills bounce, bevelled/rounded ones snap.
({double scale, Duration duration, Curve curve}) mishkatPressFeel(ButtonTemplateSpec b) {
  switch (b.shape) {
    case ButtonShapeKind.stadium:
    case ButtonShapeKind.continuous:
      return (scale: 0.95, duration: const Duration(milliseconds: 200), curve: Curves.easeOutBack);
    case ButtonShapeKind.arch:
      return (scale: 0.96, duration: const Duration(milliseconds: 160), curve: Curves.easeOutCubic);
    case ButtonShapeKind.bevel:
      return (scale: 0.98, duration: const Duration(milliseconds: 80), curve: Curves.easeOut);
    case ButtonShapeKind.rounded:
      return (scale: 0.97, duration: const Duration(milliseconds: 120), curve: Curves.easeOut);
  }
}

/// Icon container shape that echoes the template (circle for soft shapes, bevelled square, arch).
ShapeBorder mishkatIconBadgeShape(ButtonTemplateSpec b) {
  switch (b.shape) {
    case ButtonShapeKind.bevel:
      return BeveledRectangleBorder(borderRadius: BorderRadius.circular(10));
    case ButtonShapeKind.arch:
      return const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24), bottom: Radius.circular(8)));
    case ButtonShapeKind.rounded:
      return RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    case ButtonShapeKind.stadium:
    case ButtonShapeKind.continuous:
      return const CircleBorder();
  }
}
