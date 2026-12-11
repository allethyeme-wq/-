import 'package:flutter/foundation.dart';

/// Must match `version:` in pubspec.yaml (checked by a test).
const String kAppVersion = '0.1.0';

/// Backend address, injected at build time:
///   flutter build ... --dart-define=API_BASE_URL=https://api.example.com
/// Empty means "no server": the app runs on built-in safe defaults.
const String kApiBaseUrl = String.fromEnvironment('API_BASE_URL');

String currentPlatformName() => defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

/// Compares dotted numeric versions. Returns null when either is malformed.
int? compareVersions(String a, String b) {
  List<int>? parse(String v) {
    final m = RegExp(r'^(\d+)\.(\d+)\.(\d+)').firstMatch(v.trim());
    return m == null ? null : [for (var i = 1; i <= 3; i++) int.parse(m.group(i)!)];
  }

  final x = parse(a), y = parse(b);
  if (x == null || y == null) return null;
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return 0;
}
