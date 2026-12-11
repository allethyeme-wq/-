import 'package:flutter/services.dart';

import 'motion_settings.dart';

enum MishkatHaptic { selection, light, success, warning }

/// Plays haptic feedback only when the user has not disabled it.
/// Use sparingly: tab selection, save, tasbih tap, success, destructive warning.
/// Failures (unsupported device, test environment) are ignored on purpose.
void mishkatHaptic(MishkatMotion motion, MishkatHaptic kind) {
  if (!motion.haptics) return;
  final Future<void> result;
  switch (kind) {
    case MishkatHaptic.selection:
      result = HapticFeedback.selectionClick();
    case MishkatHaptic.light:
      result = HapticFeedback.lightImpact();
    case MishkatHaptic.success:
      result = HapticFeedback.mediumImpact();
    case MishkatHaptic.warning:
      result = HapticFeedback.heavyImpact();
  }
  result.catchError((Object _) {});
}
