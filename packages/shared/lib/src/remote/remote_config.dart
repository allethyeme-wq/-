import 'dart:convert';

import '../generated/remote_defaults.g.dart';

Map<String, dynamic> _deepCopy(Map<String, dynamic> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

Map<String, dynamic> _map(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// The remote-control document served by the backend (schema 1).
///
/// Parsing is deliberately lenient: anything missing or of the wrong type falls
/// back to the safe default, and unknown keys are dropped, so a server newer
/// or older than the app can never break the app. The model is immutable; the
/// `with…` methods return modified copies (used by the admin app).
class RemoteConfig {
  RemoteConfig._(this._doc);

  final Map<String, dynamic> _doc;

  static final Map<String, dynamic> _defaults =
      jsonDecode(kRemoteDefaultsJson) as Map<String, dynamic>;

  /// Safe defaults (everything enabled) used when nothing else is available.
  factory RemoteConfig.defaults() => RemoteConfig._(_deepCopy(_defaults));

  factory RemoteConfig.fromJson(Object? json) {
    final src = _map(json);
    final out = _deepCopy(_defaults);

    final sections = _map(src['sections']);
    for (final id in kRemoteSections) {
      final v = _map(sections[id])['enabled'];
      if (v is bool) (out['sections'][id] as Map)['enabled'] = v;
    }
    final features = _map(src['features']);
    for (final id in kRemoteFeatures) {
      final v = features[id];
      if (v is bool) out['features'][id] = v;
    }
    final buttons = _map(src['buttons']);
    for (final id in kRemoteButtons) {
      final v = _map(buttons[id])['visible'];
      if (v is bool) (out['buttons'][id] as Map)['visible'] = v;
    }

    final themes = _map(src['themes'])['enabled'];
    if (themes is List) {
      out['themes']['enabled'] = themes.whereType<String>().toList();
    }

    final texts = _map(src['texts']);
    out['texts'] = <String, dynamic>{
      for (final e in texts.entries)
        if (e.value is String) e.key: e.value,
    };
    if (src['texts'] == null) out['texts'] = _deepCopy(_defaults)['texts'];

    for (final group in const ['developer', 'update']) {
      final s = _map(src[group]);
      for (final k in (out[group] as Map<String, dynamic>).keys.toList()) {
        if (s[k] is String) out[group][k] = s[k];
      }
    }

    final overrides = _map(_map(src['motion'])['overrides']);
    out['motion'] = <String, dynamic>{
      'overrides': <String, dynamic>{
        for (final e in overrides.entries)
          if (e.value is int) e.key: e.value,
      },
    };

    final m = _map(src['maintenance']);
    if (m['enabled'] is bool) out['maintenance']['enabled'] = m['enabled'];
    if (m['message'] is String) out['maintenance']['message'] = m['message'];

    return RemoteConfig._(out);
  }

  /// JSON exactly as the server expects it on `PUT /v1/admin/config`.
  Map<String, dynamic> toJson() => _deepCopy(_doc);

  // ---- readers (unknown ids are treated as enabled so new app features are
  // not hidden by an older document).
  bool sectionEnabled(String id) =>
      ((_doc['sections'] as Map)[id] as Map?)?['enabled'] as bool? ?? true;
  bool featureEnabled(String id) => (_doc['features'] as Map)[id] as bool? ?? true;
  bool buttonVisible(String id) =>
      ((_doc['buttons'] as Map)[id] as Map?)?['visible'] as bool? ?? true;

  /// Theme ids the user may pick, or null when the server leaves all enabled.
  List<String>? get enabledThemeIds {
    final v = (_doc['themes'] as Map)['enabled'];
    return v is List ? List<String>.unmodifiable(v.cast<String>()) : null;
  }

  Map<String, String> get texts =>
      Map<String, String>.unmodifiable((_doc['texts'] as Map).cast<String, String>());
  String text(String key, {String fallback = ''}) => texts[key] ?? fallback;

  String get developerName => _doc['developer']['name'] as String;
  String get developerBio => _doc['developer']['bio'] as String;
  String get whatsappNumber => _doc['developer']['whatsappNumber'] as String;
  String get telegramUsername => _doc['developer']['telegramUsername'] as String;

  Map<String, int> get motionOverrides =>
      Map<String, int>.unmodifiable(((_doc['motion'] as Map)['overrides'] as Map).cast<String, int>());

  String get latestVersion => _doc['update']['latestVersion'] as String;
  String get minSupportedVersion => _doc['update']['minSupportedVersion'] as String;
  String get updateUrl => _doc['update']['url'] as String;
  String get updateNotes => _doc['update']['notes'] as String;

  bool get maintenanceEnabled => _doc['maintenance']['enabled'] as bool;
  String get maintenanceMessage => _doc['maintenance']['message'] as String;

  // ---- editors (admin app)
  RemoteConfig _edit(void Function(Map<String, dynamic> d) f) {
    final d = _deepCopy(_doc);
    f(d);
    return RemoteConfig._(d);
  }

  RemoteConfig withSection(String id, bool enabled) =>
      _edit((d) => (d['sections'] as Map)[id] = {'enabled': enabled});
  RemoteConfig withFeature(String id, bool enabled) => _edit((d) => (d['features'] as Map)[id] = enabled);
  RemoteConfig withButton(String id, bool visible) =>
      _edit((d) => (d['buttons'] as Map)[id] = {'visible': visible});
  RemoteConfig withThemes(List<String>? enabled) => _edit((d) => d['themes'] = {'enabled': enabled});
  RemoteConfig withText(String key, String? value) => _edit((d) {
        final t = d['texts'] as Map;
        if (value == null) {
          t.remove(key);
        } else {
          t[key] = value;
        }
      });
  RemoteConfig withDeveloper({String? name, String? bio, String? whatsappNumber, String? telegramUsername}) =>
      _edit((d) {
        final v = d['developer'] as Map;
        if (name != null) v['name'] = name;
        if (bio != null) v['bio'] = bio;
        if (whatsappNumber != null) v['whatsappNumber'] = whatsappNumber;
        if (telegramUsername != null) v['telegramUsername'] = telegramUsername;
      });
  RemoteConfig withMaintenance({required bool enabled, required String message}) =>
      _edit((d) => d['maintenance'] = {'enabled': enabled, 'message': message});
  RemoteConfig withUpdate({String? latestVersion, String? minSupportedVersion, String? url, String? notes}) =>
      _edit((d) {
        final v = d['update'] as Map;
        if (latestVersion != null) v['latestVersion'] = latestVersion;
        if (minSupportedVersion != null) v['minSupportedVersion'] = minSupportedVersion;
        if (url != null) v['url'] = url;
        if (notes != null) v['notes'] = notes;
      });
  RemoteConfig withMotionOverride(String key, int? ms) => _edit((d) {
        final o = (d['motion'] as Map)['overrides'] as Map;
        if (ms == null) {
          o.remove(key);
        } else {
          o[key] = ms;
        }
      });

  @override
  bool operator ==(Object other) => other is RemoteConfig && jsonEncode(_doc) == jsonEncode(other._doc);
  @override
  int get hashCode => jsonEncode(_doc).hashCode;
}

/// A config document together with its server metadata.
class RemoteConfigSnapshot {
  const RemoteConfigSnapshot({required this.version, required this.updatedAt, required this.config, this.etag});

  final int version;
  final String updatedAt;
  final RemoteConfig config;
  final String? etag;

  factory RemoteConfigSnapshot.fromJson(Map<String, dynamic> json, {String? etag}) => RemoteConfigSnapshot(
        version: (json['version'] as num).toInt(),
        updatedAt: (json['updatedAt'] ?? '') as String,
        config: RemoteConfig.fromJson(json['config']),
        etag: etag,
      );

  Map<String, dynamic> toJson() => {'version': version, 'updatedAt': updatedAt, 'config': config.toJson()};
}

class Announcement {
  const Announcement({
    required this.id,
    required this.kind,
    required this.type,
    required this.title,
    required this.body,
    required this.imageUrl,
    required this.linkUrl,
    required this.publishAt,
    this.expiresAt,
    this.platforms = const [],
    this.minAppVersion = '',
    this.maxAppVersion = '',
    this.active = true,
    this.status = 'live',
  });

  final String id;
  final String kind; // message | ad
  final String type; // info | success | warning | urgent
  final String title;
  final String body;
  final String imageUrl;
  final String linkUrl;
  final String publishAt;
  final String? expiresAt;
  // Admin-only fields (absent in the public feed).
  final List<String> platforms;
  final String minAppVersion;
  final String maxAppVersion;
  final bool active;
  final String status;

  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(
        id: j['id'] as String,
        kind: (j['kind'] ?? 'message') as String,
        type: (j['type'] ?? 'info') as String,
        title: (j['title'] ?? '') as String,
        body: (j['body'] ?? '') as String,
        imageUrl: (j['imageUrl'] ?? '') as String,
        linkUrl: (j['linkUrl'] ?? '') as String,
        publishAt: (j['publishAt'] ?? '') as String,
        expiresAt: j['expiresAt'] as String?,
        platforms: (j['platforms'] as List?)?.cast<String>() ?? const [],
        minAppVersion: (j['minAppVersion'] ?? '') as String,
        maxAppVersion: (j['maxAppVersion'] ?? '') as String,
        active: (j['active'] ?? true) as bool,
        status: (j['status'] ?? 'live') as String,
      );
}


class PushNotification {
  const PushNotification({required this.id, required this.title, required this.body, required this.platforms, required this.status, required this.sent, required this.failed});
  factory PushNotification.fromJson(Map<String, dynamic> j) => PushNotification(
        id: j['id'] as String,
        title: j['title'] as String,
        body: (j['body'] ?? '') as String,
        platforms: [for (final p in (j['platforms'] ?? const <dynamic>[]) as List) p as String],
        status: j['status'] as String,
        sent: (j['sent'] ?? 0) as int,
        failed: (j['failed'] ?? 0) as int,
      );
  final String id, title, body, status;
  final List<String> platforms;
  final int sent, failed;
}

class PushOverview {
  const PushOverview({required this.notifications, required this.android, required this.ios});
  factory PushOverview.fromJson(Map<String, dynamic> j) => PushOverview(
        notifications: [for (final n in j['notifications'] as List) PushNotification.fromJson(Map<String, dynamic>.from(n as Map))],
        android: ((j['devices'] as Map)['android'] ?? 0) as int,
        ios: ((j['devices'] as Map)['ios'] ?? 0) as int,
      );
  final List<PushNotification> notifications;
  final int android, ios;
}
