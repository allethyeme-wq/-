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
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      foregroundColor: p.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 21, fontWeight: FontWeight.w700, color: p.textPrimary),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.outline)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(spec.button.radius)),
        textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 16),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    pageTransitionsTheme: kMishkatPageTransitions,
    extensions: <ThemeExtension<dynamic>>[MishkatThemeExtension(spec)],
  );
}
