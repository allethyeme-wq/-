import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'design_lab/design_lab_page.dart';
import 'settings/app_preferences.dart';

/// Root widget of the Mishkat user app.
class MishkatApp extends StatefulWidget {
  const MishkatApp({super.key, required this.preferences});

  final AppPreferences preferences;

  @override
  State<MishkatApp> createState() => _MishkatAppState();
}

class _MishkatAppState extends State<MishkatApp> {
  late final ThemeController _theme;
  late final MotionSettings _motion;

  @override
  void initState() {
    super.initState();
    final prefs = widget.preferences;
    _theme = ThemeController(initialId: prefs.themeId)..addListener(_persistTheme);
    _motion = MotionSettings(
      level: prefs.motionLevel,
      decorativeEffects: prefs.decorativeEffects,
      haptics: prefs.haptics,
    )..addListener(_persistMotion);
  }

  void _persistTheme() => widget.preferences.saveThemeId(_theme.current.id);

  void _persistMotion() => widget.preferences.saveMotion(_motion);

  @override
  void dispose() {
    _theme.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[_theme, _motion]),
      builder: (context, _) {
        final reduced = _motion.level == MotionLevel.reduced;
        return MaterialApp(
          title: 'مِشكاة',
          debugShowCheckedModeBanner: false,
          theme: _theme.themeData,
          themeAnimationDuration: reduced ? Duration.zero : kDurationPage.defaultDuration,
          themeAnimationCurve: kCurveStandard,
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MishkatMotionScope(settings: _motion, child: child!),
          home: DesignLabPage(theme: _theme, motion: _motion),
        );
      },
    );
  }
}
