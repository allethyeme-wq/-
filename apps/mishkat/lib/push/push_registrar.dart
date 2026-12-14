import 'package:shared_preferences/shared_preferences.dart';

/// Where the device push token comes from. The production implementation (Firebase Messaging) needs the project's
/// google-services.json / GoogleService-Info.plist, which are NOT in the repository (see docs/NOTIFICATIONS_SETUP.md).
/// Until they exist, [NoPushTokenSource] is used and the app simply never registers.
abstract class PushTokenSource {
  Future<String?> token();

  /// Emits a new token whenever the push service rotates it.
  Stream<String> get onRefresh;
}

class NoPushTokenSource implements PushTokenSource {
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get onRefresh => const Stream<String>.empty();
}

/// Registers the token with the backend, once per distinct token, retrying on the next start if the network fails.
class PushRegistrar {
  PushRegistrar({
    required this.source,
    required this.register,
    required this.prefs,
    required this.enabled,
    required this.platform,
    required this.appVersion,
  });
  final PushTokenSource source;
  final Future<void> Function({required String token, required String platform, required String appVersion}) register;
  final SharedPreferences prefs;
  final bool Function() enabled;
  final String platform, appVersion;

  static const String _key = 'push.registeredToken';

  /// Returns true when a registration request succeeded during this call.
  Future<bool> sync() async {
    if (!enabled()) return false;
    final t = await source.token();
    if (t == null || t.isEmpty) return false;
    return _send(t);
  }

  Future<bool> _send(String t) async {
    if (prefs.getString(_key) == t) return false;
    try {
      await register(token: t, platform: platform, appVersion: appVersion);
      await prefs.setString(_key, t);
      return true;
    } catch (_) {
      return false; // retried at the next launch/resume
    }
  }

  void listen() => source.onRefresh.listen((t) => enabled() ? _send(t) : null);
}
