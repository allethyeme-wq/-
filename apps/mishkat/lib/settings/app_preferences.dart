import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/live_backgrounds.dart';

/// Local, on-device user preferences (theme and motion). Server-controlled
/// settings (enabled themes, remote texts) are added in Phase 2.
class AppPreferences {
  AppPreferences(this._prefs) {
    LiveBackgrounds.load(_prefs);
  }

  final SharedPreferences _prefs;

  /// Underlying storage, shared with feature stores (e.g. the Quran reader).
  SharedPreferences get raw => _prefs;

  static const String _kTheme = 'theme_id';
  static const String _kMotion = 'motion_level';
  static const String _kDecorative = 'decorative_effects';
  static const String _kHaptics = 'haptics';

  String? get themeId => _prefs.getString(_kTheme);

  MotionLevel get motionLevel =>
      _prefs.getString(_kMotion) == 'reduced' ? MotionLevel.reduced : MotionLevel.normal;

  bool get decorativeEffects => _prefs.getBool(_kDecorative) ?? true;

  bool get haptics => _prefs.getBool(_kHaptics) ?? true;

  Future<void> saveThemeId(String id) => _prefs.setString(_kTheme, id);

  Future<void> saveMotion(MotionSettings m) async {
    await _prefs.setString(_kMotion, m.level == MotionLevel.reduced ? 'reduced' : 'normal');
    await _prefs.setBool(_kDecorative, m.decorativeEffects);
    await _prefs.setBool(_kHaptics, m.haptics);
  }
}
