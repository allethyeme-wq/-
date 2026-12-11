import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

/// Wraps [child] in a Mishkat-themed, right-to-left app for widget tests.
Widget mishkatTestApp(
  Widget child, {
  MishkatThemeSpec? spec,
  MotionSettings? motion,
  Map<String, int> remoteOverridesMs = const <String, int>{},
}) {
  final theme = buildMishkatTheme(spec ?? kBuiltInThemeSpecs.first);
  final settings = motion ?? MotionSettings();
  return MaterialApp(
    theme: theme,
    builder: (context, app) => Directionality(
      textDirection: TextDirection.rtl,
      child: MishkatMotionScope(
        settings: settings,
        remoteOverridesMs: remoteOverridesMs,
        child: app!,
      ),
    ),
    home: Scaffold(body: Center(child: child)),
  );
}
