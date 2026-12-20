import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'design_lab/design_lab_page.dart';
import 'home/app_services.dart';
import 'home/home_page.dart';
import 'push/push_registrar.dart';
import 'remote/remote_controller.dart';
import 'remote/remote_overlay.dart';
import 'settings/app_preferences.dart';
import 'ui/glass.dart';

/// Root widget of the Mishkat user app.
class MishkatApp extends StatefulWidget {
  const MishkatApp({
    super.key,
    required this.preferences,
    this.remoteFactory,
    this.startOnLab = false,
    this.servicesFactory,
    this.pushFactory,
  });

  /// Opens the design lab as the first screen (kept so the Phase 1/2 behaviour
  /// tests keep running unchanged). Production starts on the real home screen.
  final bool startOnLab;

  /// Builds the feature services (notifications, GPS, cities); replaced in tests.
  final Future<AppServices> Function(bool Function() notificationsEnabled)? servicesFactory;

  /// Builds the push-token registrar (null = push disabled, e.g. no Firebase project yet).
  final PushRegistrar? Function(bool Function() enabled)? pushFactory;

  final AppPreferences preferences;

  /// Builds the server connection (null result = run on built-in defaults).
  /// Injected so tests can use a fake server; production uses [createRemoteController].
  final RemoteController? Function(ThemeController theme)? remoteFactory;

  @override
  State<MishkatApp> createState() => _MishkatAppState();
}

class _MishkatAppState extends State<MishkatApp> with WidgetsBindingObserver {
  late final ThemeController _theme;
  late final MotionSettings _motion;
  RemoteController? _remote;
  Future<AppServices>? _services;
  PushRegistrar? _push;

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
    _remote = widget.remoteFactory?.call(_theme);
    if (!widget.startOnLab) {
      bool enabled() => (_remote?.config ?? RemoteConfig.defaults()).featureEnabled('prayerNotifications');
      _services = widget.servicesFactory != null
          ? widget.servicesFactory!(enabled)
          : loadAppServices(widget.preferences.raw,
              featureNotifications: true,
              notificationsEnabled: enabled,
              ios: defaultTargetPlatform == TargetPlatform.iOS);
    }
    _push = widget.pushFactory?.call(() => (_remote?.config ?? RemoteConfig.defaults()).featureEnabled('pushNotifications'));
    _push?.listen();
    _push?.sync();
    if (_remote != null) {
      WidgetsBinding.instance.addObserver(this);
      _remote!.addListener(_onRemote);
      _remote!.refresh();
    }
  }

  void _onRemote() => setState(() {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _remote?.refresh();
      _services?.then((s) => s.scheduler.sync());
      _push?.sync();
    }
  }

  void _persistTheme() => widget.preferences.saveThemeId(_theme.current.id);

  void _persistMotion() => widget.preferences.saveMotion(_motion);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _remote?.removeListener(_onRemote);
    _remote?.dispose();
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
          theme: _theme.themeData.copyWith(
            scaffoldBackgroundColor: Colors.transparent,
            pageTransitionsTheme: const PageTransitionsTheme(builders: <TargetPlatform, PageTransitionsBuilder>{
              TargetPlatform.android: _GlassPageTransitions(),
              TargetPlatform.iOS: _GlassPageTransitions(),
              TargetPlatform.macOS: _GlassPageTransitions(),
              TargetPlatform.linux: _GlassPageTransitions(),
              TargetPlatform.windows: _GlassPageTransitions(),
              TargetPlatform.fuchsia: _GlassPageTransitions(),
            }),
          ),
          themeAnimationDuration: reduced ? Duration.zero : kDurationPage.defaultDuration,
          themeAnimationCurve: kCurveStandard,
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MishkatMotionScope(
            settings: _motion,
            remoteOverridesMs: _remote?.motionOverrides ?? const <String, int>{},
            child: GlassBackdrop(child: _remote == null ? child! : RemoteOverlay(controller: _remote!, child: child!)),
          ),
          home: widget.startOnLab
              ? DesignLabPage(
                  theme: _theme,
                  motion: _motion,
                  quranPrefs: widget.preferences.raw,
                  config: _remote?.config,
                )
              : HomePage(
                  theme: _theme,
                  motion: _motion,
                  prefs: widget.preferences.raw,
                  config: _remote?.config ?? RemoteConfig.defaults(),
                  servicesFuture: _services!,
                ),
        );
      },
    );
  }
}

/// Page change: the new page fades in over its own opaque glass backdrop with a tiny settle (0.985 → 1).
/// Cheap (one fade + one scale), so it costs almost no battery; instant under reduced motion.
class _GlassPageTransitions extends PageTransitionsBuilder {
  const _GlassPageTransitions();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (MishkatMotion.of(context).reduced) return child;
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(scale: Tween<double>(begin: 0.985, end: 1).animate(curved), child: GlassBackdrop(child: child)),
    );
  }
}
