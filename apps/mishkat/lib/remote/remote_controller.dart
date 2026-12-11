import 'package:flutter/foundation.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'app_info.dart';

/// Holds what the server controls: feature flags, texts, themes, motion,
/// maintenance/update state and announcements. Always usable: before the first
/// answer, offline, or with no server configured it serves safe defaults.
class RemoteController extends ChangeNotifier {
  RemoteController({
    required this.loader,
    required this.fetchMessages,
    required this.theme,
    required this.appVersion,
  });

  final RemoteConfigLoader loader;
  final Future<List<Announcement>> Function() fetchMessages;
  final ThemeController theme;
  final String appVersion;

  RemoteConfig _config = RemoteConfig.defaults();
  int _version = 0;
  List<Announcement> _messages = const <Announcement>[];
  final Set<String> _dismissed = <String>{};
  bool _loaded = false;

  RemoteConfig get config => _config;
  int get version => _version;
  bool get loaded => _loaded;

  /// Messages not yet dismissed in this session, urgent first (server order kept).
  List<Announcement> get visibleMessages =>
      _messages.where((m) => !_dismissed.contains(m.id)).toList(growable: false);

  Map<String, int> get motionOverrides => _config.motionOverrides;

  bool get maintenance => _config.maintenanceEnabled;

  /// The installed version is below the minimum the server still supports.
  bool get updateRequired {
    final min = _config.minSupportedVersion;
    if (min.isEmpty) return false;
    final c = compareVersions(appVersion, min);
    return c != null && c < 0;
  }

  /// A newer version exists (optional update).
  bool get updateAvailable {
    final latest = _config.latestVersion;
    if (latest.isEmpty || updateRequired) return false;
    final c = compareVersions(appVersion, latest);
    return c != null && c < 0;
  }

  void dismiss(String messageId) {
    if (_dismissed.add(messageId)) notifyListeners();
  }

  /// Loads config (server > cache > defaults) and messages, then applies them.
  Future<void> refresh() async {
    final snap = await loader.load();
    _config = snap.config;
    _version = snap.version;
    theme.applyRemoteEnabledIds(_config.enabledThemeIds);
    try {
      _messages = await fetchMessages();
    } catch (_) {
      // keep the previous list when offline
    }
    _loaded = true;
    notifyListeners();
  }
}

/// Wires the controller to the real HTTP API and local cache. Returns null
/// when no server address was configured.
RemoteController? createRemoteController({
  required String baseUrl,
  required ThemeController theme,
  required ConfigCache cache,
  required String appVersion,
  required String platform,
  PublicApi? api,
}) {
  if (baseUrl.isEmpty) return null;
  final a = api ?? PublicApi(baseUrl: baseUrl);
  return RemoteController(
    loader: RemoteConfigLoader(fetch: (etag) => a.fetchConfig(etag: etag), cache: cache),
    fetchMessages: () => a.fetchMessages(platform: platform, appVersion: appVersion),
    theme: theme,
    appVersion: appVersion,
  );
}
