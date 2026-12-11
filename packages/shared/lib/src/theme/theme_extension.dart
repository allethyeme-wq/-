import 'package:flutter/material.dart';

import '../generated/theme_tokens.g.dart';
import 'theme_spec.dart';

/// Carries the full Mishkat theme spec (button template, nav template,
/// ornament, palette) inside Flutter's [ThemeData].
@immutable
class MishkatThemeExtension extends ThemeExtension<MishkatThemeExtension> {
  const MishkatThemeExtension(this.spec);

  final MishkatThemeSpec spec;

  @override
  MishkatThemeExtension copyWith({MishkatThemeSpec? spec}) => MishkatThemeExtension(spec ?? this.spec);

  @override
  MishkatThemeExtension lerp(ThemeExtension<MishkatThemeExtension>? other, double t) {
    if (other is! MishkatThemeExtension) return this;
    // Colours blend smoothly (no flicker); discrete templates switch halfway.
    final target = t < 0.5 ? spec : other.spec;
    return MishkatThemeExtension(
      target.withPalette(MishkatPalette.lerp(spec.palette, other.spec.palette, t)),
    );
  }
}

extension MishkatThemeContext on BuildContext {
  /// The active Mishkat theme spec. Falls back to the white identity if the
  /// widget tree was not built with [buildMishkatTheme].
  MishkatThemeSpec get mishkat =>
      Theme.of(this).extension<MishkatThemeExtension>()?.spec ?? kBuiltInThemeSpecs.first;
}
