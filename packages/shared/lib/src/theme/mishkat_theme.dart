import 'package:flutter/material.dart';

import '../motion/page_transitions.dart';
import 'theme_extension.dart';
import 'theme_spec.dart';

Color _onColor(Color c) =>
    ThemeData.estimateBrightnessForColor(c) == Brightness.dark ? Colors.white : Colors.black;

/// Builds a Flutter [ThemeData] from a Mishkat theme spec.
ThemeData buildMishkatTheme(MishkatThemeSpec spec) {
  final p = spec.palette;
  final scheme = ColorScheme(
    brightness: spec.brightness,
    primary: p.primary,
    onPrimary: p.onPrimary,
    secondary: p.accent,
    onSecondary: _onColor(p.accent),
    error: p.danger,
    onError: _onColor(p.danger),
    surface: p.surface,
    onSurface: p.textPrimary,
    outline: p.outline,
    surfaceContainerHighest: p.surfaceAlt,
    onSurfaceVariant: p.textSecondary,
  );

  final base = ThemeData(
    brightness: spec.brightness,
    useMaterial3: true,
    fontFamily: 'IBMPlexSansArabic',
    package: 'mishkat_shared',
  );
  final textTheme = base.textTheme.apply(
    bodyColor: p.textPrimary,
    displayColor: p.textPrimary,
  );

  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    dividerColor: p.outline,
    textTheme: textTheme,
    pageTransitionsTheme: kMishkatPageTransitions,
    extensions: <ThemeExtension<dynamic>>[MishkatThemeExtension(spec)],
  );
}
