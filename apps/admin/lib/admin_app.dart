import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'pages/dashboard_page.dart';
import 'pages/login_page.dart';
import 'state/admin_controller.dart';

/// Backend address injected at build time: --dart-define=API_BASE_URL=https://...
const String kApiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// Standalone developer dashboard. It shares the design system with the user
/// app but is a separate app with its own identity and build outputs.
class MishkatAdminApp extends StatefulWidget {
  const MishkatAdminApp({super.key, this.api});

  /// Null means no server address was configured at build time.
  final AdminApi? api;

  @override
  State<MishkatAdminApp> createState() => _MishkatAdminAppState();
}

class _MishkatAdminAppState extends State<MishkatAdminApp> {
  final MotionSettings _motion = MotionSettings();
  late final ThemeData _theme = buildMishkatTheme(kBuiltInThemeSpecs.first);
  late final AdminController? _controller = widget.api == null ? null : AdminController(widget.api!);
  final GlobalKey<NavigatorState> _navigator = GlobalKey<NavigatorState>();
  bool _wasSignedIn = false;

  /// When the session ends (logout, expired, revoked) drop every pushed page so the login page is shown.
  void _onAuthChange() {
    final now = _controller!.signedIn;
    if (_wasSignedIn && !now) _navigator.currentState?.popUntil((r) => r.isFirst);
    _wasSignedIn = now;
  }

  @override
  void initState() {
    super.initState();
    _controller?.addListener(_onAuthChange);
    _controller?.start();
  }

  @override
  void dispose() {
    _controller?.removeListener(_onAuthChange);
    _controller?.dispose();
    _motion.dispose();
    super.dispose();
  }

  Widget _home() {
    final c = _controller;
    if (c == null) {
      return const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('لم يُضبط عنوان الخادم في هذا الإصدار (API_BASE_URL).', textAlign: TextAlign.center),
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        if (c.starting) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        return c.signedIn ? DashboardPage(controller: c) : LoginPage(controller: c);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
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
      home: _home(),
    );
  }
}
