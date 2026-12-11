import 'package:flutter/foundation.dart';

/// A duration (or interaction time) with a safe range. Remote configuration may
/// override the default, but never outside [minMs]..[maxMs]; this prevents a
/// remote change from breaking or slowing the interface.
@immutable
class MotionRange {
  const MotionRange(this.defaultMs, this.minMs, this.maxMs);

  final int defaultMs;
  final int minMs;
  final int maxMs;

  Duration get defaultDuration => Duration(milliseconds: defaultMs);

  /// Clamps [ms] into the safe range. `null` returns the default.
  int clamp(int? ms) {
    if (ms == null) return defaultMs;
    if (ms < minMs) return minMs;
    if (ms > maxMs) return maxMs;
    return ms;
  }

  Duration clampDuration(int? ms) => Duration(milliseconds: clamp(ms));
}
