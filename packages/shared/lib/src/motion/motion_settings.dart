import 'package:flutter/widgets.dart';

import '../generated/motion_tokens.g.dart';
import 'motion_range.dart';

/// User-selectable motion level (Settings → Motion).
enum MotionLevel { normal, reduced }

/// User motion preferences. Held by the app and exposed with [MishkatMotionScope].
class MotionSettings extends ChangeNotifier {
  MotionSettings({
    MotionLevel level = MotionLevel.normal,
    bool decorativeEffects = true,
    bool haptics = true,
  })  : _level = level,
        _decorativeEffects = decorativeEffects,
        _haptics = haptics;

  MotionLevel _level;
  bool _decorativeEffects;
  bool _haptics;

  MotionLevel get level => _level;
  bool get decorativeEffects => _decorativeEffects;
  bool get haptics => _haptics;

  set level(MotionLevel v) {
    if (v == _level) return;
    _level = v;
    notifyListeners();
  }

  set decorativeEffects(bool v) {
    if (v == _decorativeEffects) return;
    _decorativeEffects = v;
    notifyListeners();
  }

  set haptics(bool v) {
    if (v == _haptics) return;
    _haptics = v;
    notifyListeners();
  }
}

/// Resolved motion policy for the current build context. Combines the user's
/// setting with the operating system "reduce motion" accessibility flag.
@immutable
class MishkatMotion {
  const MishkatMotion({
    required this.reduced,
    required this.decorative,
    required this.haptics,
    this.remoteOverridesMs = const <String, int>{},
  });

  /// Safe defaults used when nothing is provided (e.g. server unreachable).
  static const MishkatMotion defaults = MishkatMotion(reduced: false, decorative: true, haptics: true);

  final bool reduced;
  final bool decorative;
  final bool haptics;

  /// Optional per-token overrides from the server ("button", "page", ...).
  /// Always clamped into the safe range of each token.
  final Map<String, int> remoteOverridesMs;

  static MishkatMotion of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<MishkatMotionScope>();
    final base = scope?.resolved ?? defaults;
    final media = MediaQuery.maybeOf(context);
    final osReduced = (media?.disableAnimations ?? false) || (media?.accessibleNavigation ?? false);
    if (osReduced && !base.reduced) {
      return MishkatMotion(
        reduced: true,
        decorative: base.decorative,
        haptics: base.haptics,
        remoteOverridesMs: base.remoteOverridesMs,
      );
    }
    return base;
  }

  Duration _resolve(String key, MotionRange range) {
    if (reduced) return Duration.zero;
    return range.clampDuration(remoteOverridesMs[key]);
  }

  /// Motion durations. Reduced motion makes every transition instant while all
  /// functionality keeps working.
  Duration get micro => _resolve('micro', kDurationMicro);
  Duration get button => _resolve('button', kDurationButton);
  Duration get page => _resolve('page', kDurationPage);
  Duration get overlay => _resolve('overlay', kDurationOverlay);
  Duration get celebrate => _resolve('celebrate', kDurationCelebrate);

  /// Whether decorative ornaments / glow / blur should be drawn.
  bool get showDecorations => decorative && !reduced;
}

/// Provides [MotionSettings] to the subtree.
class MishkatMotionScope extends InheritedNotifier<MotionSettings> {
  const MishkatMotionScope({
    super.key,
    required MotionSettings settings,
    this.remoteOverridesMs = const <String, int>{},
    required super.child,
  }) : super(notifier: settings);

  final Map<String, int> remoteOverridesMs;

  MotionSettings get settings => notifier!;

  MishkatMotion get resolved => MishkatMotion(
        reduced: settings.level == MotionLevel.reduced,
        decorative: settings.decorativeEffects,
        haptics: settings.haptics,
        remoteOverridesMs: remoteOverridesMs,
      );

  @override
  bool updateShouldNotify(covariant MishkatMotionScope oldWidget) =>
      super.updateShouldNotify(oldWidget) || oldWidget.remoteOverridesMs != remoteOverridesMs;
}
