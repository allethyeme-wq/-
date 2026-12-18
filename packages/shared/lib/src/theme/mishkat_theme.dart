import 'package:flutter/material.dart';

import '../buttons/button_look.dart';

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
      shape: spec.isBase
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.outline))
          : mishkatSurfaceShape(spec.button, borderColor: p.outline),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primary,
      foregroundColor: buttonForeground(spec),
      focusColor: Colors.transparent,
      hoverColor: Colors.transparent,
      shape: const CircleBorder(),
    ),
    filledButtonTheme: FilledButtonThemeData(style: _filledStyle(spec, textTheme)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: p.primary,
        side: BorderSide(color: p.primary, width: spec.button.borderWidth > 0 ? spec.button.borderWidth : 1.2),
        shape: mishkatButtonShape(spec.button, borderColor: p.primary, borderWidth: 0),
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

ButtonStyle _filledStyle(MishkatThemeSpec spec, TextTheme textTheme) {
  final p = spec.palette;
  final b = spec.button;
  final outlined = b.fill == ButtonFill.outlined;
  final tonal = b.fill == ButtonFill.tonal;
  return FilledButton.styleFrom(
    minimumSize: const Size(48, 48),
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
    backgroundColor: outlined ? Colors.transparent : (tonal ? tonalFill(p) : p.primary),
    foregroundColor: buttonForeground(spec),
    elevation: outlined ? 0 : b.elevation.toDouble(),
    shadowColor: b.glow > 0 ? p.primary : Colors.black,
    shape: mishkatButtonShape(b,
        borderColor: p.primary, borderWidth: outlined ? (b.borderWidth > 0 ? b.borderWidth : 1.2) : b.borderWidth),
    textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 16),
  );
}
