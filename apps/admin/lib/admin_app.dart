import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'status_page.dart';

/// Standalone developer dashboard. It shares the design system with the user
/// app but is a separate app with its own identity and build outputs.
class MishkatAdminApp extends StatefulWidget {
  const MishkatAdminApp({super.key});

  @override
  State<MishkatAdminApp> createState() => _MishkatAdminAppState();
}

class _MishkatAdminAppState extends State<MishkatAdminApp> {
  final MotionSettings _motion = MotionSettings();
  late final ThemeData _theme = buildMishkatTheme(kBuiltInThemeSpecs.first);

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'لوحة تحكم مِشكاة',
      debugShowCheckedModeBanner: false,
      theme: _theme,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MishkatMotionScope(settings: _motion, child: child!),
      home: const AdminStatusPage(),
    );
  }
}
