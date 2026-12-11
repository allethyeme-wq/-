import 'dart:ui' show Brightness, Color;

import 'package:flutter/foundation.dart' show immutable;

/// Shape family used by a theme's button template.
enum ButtonShapeKind { rounded, stadium, bevel, arch, continuous }

/// How a theme fills its buttons.
enum ButtonFill { solid, gradient, outlined, tonal }

/// Shape family of the bottom navigation bar.
enum NavShapeKind { pill, rounded, bevel }

@immutable
class MishkatPalette {
  const MishkatPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.primary,
    required this.primaryEnd,
    required this.onPrimary,
    required this.accent,
    required this.textPrimary,
    required this.textSecondary,
    required this.outline,
    required this.success,
    required this.danger,
  });

  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color primary;
  final Color primaryEnd;
  final Color onPrimary;
  final Color accent;
  final Color textPrimary;
  final Color textSecondary;
  final Color outline;
  final Color success;
  final Color danger;

  /// Smoothly blends two palettes (used while switching themes).
  static MishkatPalette lerp(MishkatPalette a, MishkatPalette b, double t) {
    Color mix(Color x, Color y) => Color.lerp(x, y, t) ?? y;
    return MishkatPalette(
      background: mix(a.background, b.background),
      surface: mix(a.surface, b.surface),
      surfaceAlt: mix(a.surfaceAlt, b.surfaceAlt),
      primary: mix(a.primary, b.primary),
      primaryEnd: mix(a.primaryEnd, b.primaryEnd),
      onPrimary: mix(a.onPrimary, b.onPrimary),
      accent: mix(a.accent, b.accent),
      textPrimary: mix(a.textPrimary, b.textPrimary),
      textSecondary: mix(a.textSecondary, b.textSecondary),
      outline: mix(a.outline, b.outline),
      success: mix(a.success, b.success),
      danger: mix(a.danger, b.danger),
    );
  }
}

/// Describes the look of buttons for one theme. Not only a colour swap:
/// shape, border, fill style, glow and elevation all change per theme.
@immutable
class ButtonTemplateSpec {
  const ButtonTemplateSpec({
    required this.shape,
    required this.radius,
    required this.borderWidth,
    required this.fill,
    required this.glow,
    required this.elevation,
  });

  final ButtonShapeKind shape;
  final double radius;
  final double borderWidth;
  final ButtonFill fill;

  /// 0..1 strength of the soft glow behind the button.
  final double glow;
  final double elevation;
}

@immutable
class NavTemplateSpec {
  const NavTemplateSpec({required this.shape, required this.glass});

  final NavShapeKind shape;

  /// Whether the bar uses the glass (blur) treatment when effects are enabled.
  final bool glass;
}

@immutable
class MishkatThemeSpec {
  const MishkatThemeSpec({
    required this.id,
    required this.nameAr,
    required this.isBase,
    required this.brightness,
    required this.palette,
    required this.button,
    required this.nav,
    required this.ornament,
  });

  final String id;
  final String nameAr;

  /// True only for the default white identity.
  final bool isBase;
  final Brightness brightness;
  final MishkatPalette palette;
  final ButtonTemplateSpec button;
  final NavTemplateSpec nav;

  /// Identifier of the decorative ornament set (applied only when decorative
  /// effects are enabled).
  final String ornament;

  MishkatThemeSpec withPalette(MishkatPalette p) => MishkatThemeSpec(
        id: id,
        nameAr: nameAr,
        isBase: isBase,
        brightness: brightness,
        palette: p,
        button: button,
        nav: nav,
        ornament: ornament,
      );
}
