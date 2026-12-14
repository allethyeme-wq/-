import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'remote_config.dart';

/// Any non-2xx answer or network failure. `status` is 0 for network problems.
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, [this.details]);

  final int status;
  final String code;
  final String message;
  final Object? details;

  bool get isNetwork => status == 0;
  bool get isUnauthorized => status == 401;
  bool get isConflict => status == 409;

  @override
  String toString() => 'ApiException($status, $code, $message)';
}

Uri _uri(String base, String path, [Map<String, String>? query]) {
  final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  return Uri.parse('$b$path').replace(queryParameters: query == null || query.isEmpty ? null : query);
}

dynamic _decode(http.Response r) {
  if (r.body.isEmpty) return null;
  try {
    return jsonDecode(utf8.decode(r.bodyBytes));
  } catch (_) {
    return null;
  }
}

ApiException _errorFrom(http.Response r) {
  final body = _decode(r);
  final err = body is Map ? body['error'] : null;
  if (err is Map) {
    return ApiException(r.statusCode, (err['code'] ?? 'error') as String, (err['message'] ?? '') as String, err['details']);
  }
  return ApiException(r.statusCode, 'error', 'HTTP ${r.statusCode}');
}

Future<http.Response> _send(Future<http.Response> Function() call, Duration timeout) async {
  try {
    return await call().timeout(timeout);
  } on TimeoutException {
    throw ApiException(0, 'timeout', 'The server did not answer in time');
  } on http.ClientException catch (e) {
    throw ApiException(0, 'network', e.message);
  } catch (e) {
    if (e is ApiException) rethrow;
    throw ApiException(0, 'network', e.toString());
  }
}

/// Outcome of a conditional config fetch.
class ConfigFetch {
  const ConfigFetch.notModified() : snapshot = null;
  const ConfigFetch.fresh(RemoteConfigSnapshot this.snapshot);

  final RemoteConfigSnapshot? snapshot;
  bool get notModified => snapshot == null;
}

/// Endpoints the user app reads. No authentication.
class PublicApi {
  PublicApi({required this.baseUrl, http.Client? client, this.timeout = const Duration(seconds: 10)})
      : _client = client ?? http.Client();

  final String baseUrl;
  final Duration timeout;
  final http.Client _client;

  Future<ConfigFetch> fetchConfig({String? etag}) async {
    final r = await _send(
      () => _client.get(_uri(baseUrl, '/v1/config'), headers: {if (etag != null) 'If-None-Match': etag}),
      timeout,
    );
    if (r.statusCode == 304) return const ConfigFetch.notModified();
    if (r.statusCode != 200) throw _errorFrom(r);
    final body = _decode(r);
    if (body is! Map<String, dynamic>) throw ApiException(r.statusCode, 'bad_response', 'Unexpected response');
    return ConfigFetch.fresh(RemoteConfigSnapshot.fromJson(body, etag: r.headers['etag']));
  }

  /// Registers (or refreshes) this device's push token. The token comes from FCM; this class never sees keys.
  Future<void> registerDevice({required String token, required String platform, required String appVersion, String locale = ''}) async {
    final res = await _client.post(
      _uri(baseUrl, '/v1/devices', const <String, String>{}),
      headers: const <String, String>{'content-type': 'application/json'},
      body: jsonEncode(<String, String>{'token': token, 'platform': platform, 'appVersion': appVersion, 'locale': locale}),
    );
    if (res.statusCode != 204) throw ApiException(res.statusCode, 'device', 'تعذّر تسجيل الجهاز');
  }

  Future<List<Announcement>> fetchMessages({required String platform, required String appVersion}) async {
    final r = await _send(
      () => _client.get(_uri(baseUrl, '/v1/messages', {'platform': platform, 'appVersion': appVersion})),
      timeout,
    );
    if (r.statusCode != 200) throw _errorFrom(r);
    final body = _decode(r);
    final list = body is Map ? body['messages'] : null;
    if (list is! List) throw ApiException(r.statusCode, 'bad_response', 'Unexpected response');
    return [for (final m in list) Announcement.fromJson(Map<String, dynamic>.from(m as Map))];
  }

  void close() => _client.close();
}

class AdminTokens {
  const AdminTokens({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;

  factory AdminTokens.fromJson(Map<String, dynamic> j) =>
      AdminTokens(accessToken: j['accessToken'] as String, refreshToken: j['refreshToken'] as String);
}

/// Where the admin app keeps its session. The real app uses secure storage;
/// tests use [MemoryTokenStore].
abstract class TokenStore {
  Future<AdminTokens?> read();
  Future<void> write(AdminTokens tokens);
  Future<void> clear();
}

class MemoryTokenStore implements TokenStore {
  AdminTokens? _t;
  @override
  Future<AdminTokens?> read() async => _t;
  @override
  Future<void> write(AdminTokens tokens) async => _t = tokens;
  @override
  Future<void> clear() async => _t = null;
}

class AdminProfile {
  const AdminProfile({required this.id, required this.username, required this.permissions});

  final String id;
  final String username;
  final List<String> permissions;

  bool can(String permission) => permissions.contains(permission);

  factory AdminProfile.fromJson(Map<String, dynamic> j) => AdminProfile(
        id: j['id'] as String,
        username: j['username'] as String,
        permissions: (j['permissions'] as List).cast<String>(),
      );
}

class ConfigVersionInfo {
  const ConfigVersionInfo({
    required this.version,
    required this.createdAt,
    required this.createdByUsername,
    required this.note,
    this.rolledBackFrom,
  });

  final int version;
  final String createdAt;
  final String? createdByUsername;
  final String note;
  final int? rolledBackFrom;

  factory ConfigVersionInfo.fromJson(Map<String, dynamic> j) => ConfigVersionInfo(
        version: (j['version'] as num).toInt(),
        createdAt: (j['createdAt'] ?? '') as String,
        createdByUsername: j['createdByUsername'] as String?,
        note: (j['note'] ?? '') as String,
        rolledBackFrom: (j['rolledBackFrom'] as num?)?.toInt(),
      );
}

class AuditEntry {
  const AuditEntry({required this.at, required this.adminUsername, required this.action, required this.entity, required this.entityId});

  final String at;
  final String? adminUsername;
  final String action;
  final String entity;
  final String entityId;

  factory AuditEntry.fromJson(Map<String, dynamic> j) => AuditEntry(
        at: (j['at'] ?? '') as String,
        adminUsername: j['adminUsername'] as String?,
        action: (j['action'] ?? '') as String,
        entity: (j['entity'] ?? '') as String,
        entityId: (j['entityId'] ?? '') as String,
      );
}

/// Developer endpoints. Sends the bearer token, and transparently refreshes
/// it once when the server answers 401 (the refresh token rotates each time).
class AdminApi {
  AdminApi({required this.baseUrl, required this.tokens, http.Client? client, this.timeout = const Duration(seconds: 15)})
      : _client = client ?? http.Client();

  final String baseUrl;
  final TokenStore tokens;
  final Duration timeout;
  final http.Client _client;

  Map<String, String> get _json => const {'content-type': 'application/json'};

  Future<AdminProfile> login(String username, String password) async {
    final r = await _send(
      () => _client.post(_uri(baseUrl, '/v1/admin/auth/login'), headers: _json, body: jsonEncode({'username': username, 'password': password})),
      timeout,
    );
    if (r.statusCode != 200) throw _errorFrom(r);
    final b = _decode(r) as Map<String, dynamic>;
    await tokens.write(AdminTokens.fromJson(Map<String, dynamic>.from(b['tokens'] as Map)));
    return AdminProfile.fromJson(Map<String, dynamic>.from(b['admin'] as Map));
  }

  Future<bool> _refresh(String refreshToken) async {
    final r = await _send(
      () => _client.post(_uri(baseUrl, '/v1/admin/auth/refresh'), headers: _json, body: jsonEncode({'refreshToken': refreshToken})),
      timeout,
    );
    if (r.statusCode != 200) {
      if (r.statusCode == 401) await tokens.clear();
      return false;
    }
    final b = _decode(r) as Map<String, dynamic>;
    await tokens.write(AdminTokens.fromJson(Map<String, dynamic>.from(b['tokens'] as Map)));
    return true;
  }

  Future<http.Response> _authed(String method, String path, {Object? body, Map<String, String>? query, bool retry = true}) async {
    final t = await tokens.read();
    if (t == null) throw ApiException(401, 'unauthorized', 'Not signed in');
    final r = await _send(() async {
      final req = http.Request(method, _uri(baseUrl, path, query))
        ..headers['authorization'] = 'Bearer ${t.accessToken}';
      if (body != null) {
        req.headers['content-type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      return http.Response.fromStream(await _client.send(req));
    }, timeout);
    if (r.statusCode == 401 && retry && await _refresh(t.refreshToken)) {
      return _authed(method, path, body: body, query: query, retry: false);
    }
    if (r.statusCode >= 400) throw _errorFrom(r);
    return r;
  }

  Future<AdminProfile?> restoreSession() async {
    if (await tokens.read() == null) return null;
    try {
      return await me();
    } on ApiException catch (e) {
      if (e.isUnauthorized) return null;
      rethrow;
    }
  }

  Future<AdminProfile> me() async {
    final b = _decode(await _authed('GET', '/v1/admin/me')) as Map<String, dynamic>;
    return AdminProfile.fromJson(Map<String, dynamic>.from(b['admin'] as Map));
  }

  Future<void> logout() async {
    try {
      await _authed('POST', '/v1/admin/auth/logout', retry: false);
    } on ApiException {
      // Even if the server is unreachable or the session is already dead, forget it locally.
    } finally {
      await tokens.clear();
    }
  }

  Future<RemoteConfigSnapshot> getConfig() async =>
      RemoteConfigSnapshot.fromJson(_decode(await _authed('GET', '/v1/admin/config')) as Map<String, dynamic>);

  /// Throws an [ApiException] with `isConflict` when [baseVersion] is stale.
  Future<RemoteConfigSnapshot> putConfig(RemoteConfig config, {required int baseVersion, String note = ''}) async =>
      RemoteConfigSnapshot.fromJson(
        _decode(await _authed('PUT', '/v1/admin/config', body: {'config': config.toJson(), 'baseVersion': baseVersion, 'note': note}))
            as Map<String, dynamic>,
      );

  Future<List<ConfigVersionInfo>> versions({int limit = 50}) async {
    final b = _decode(await _authed('GET', '/v1/admin/config/versions', query: {'limit': '$limit'})) as Map<String, dynamic>;
    return [for (final v in b['versions'] as List) ConfigVersionInfo.fromJson(Map<String, dynamic>.from(v as Map))];
  }

  Future<RemoteConfigSnapshot> rollback(int toVersion, {String note = ''}) async =>
      RemoteConfigSnapshot.fromJson(
        _decode(await _authed('POST', '/v1/admin/config/rollback', body: {'toVersion': toVersion, 'note': note})) as Map<String, dynamic>,
      );

  Future<List<Announcement>> listMessages() async {
    final b = _decode(await _authed('GET', '/v1/admin/messages')) as Map<String, dynamic>;
    return [for (final m in b['messages'] as List) Announcement.fromJson(Map<String, dynamic>.from(m as Map))];
  }

  Future<Announcement> createMessage(Map<String, dynamic> fields) async =>
      Announcement.fromJson(_decode(await _authed('POST', '/v1/admin/messages', body: fields)) as Map<String, dynamic>);

  Future<Announcement> updateMessage(String id, Map<String, dynamic> patch) async =>
      Announcement.fromJson(_decode(await _authed('PATCH', '/v1/admin/messages/$id', body: patch)) as Map<String, dynamic>);

  Future<void> deleteMessage(String id) async {
    await _authed('DELETE', '/v1/admin/messages/$id');
  }

  Future<PushOverview> listNotifications() async =>
      PushOverview.fromJson(_decode(await _authed('GET', '/v1/admin/notifications')) as Map<String, dynamic>);

  Future<PushNotification> createNotification(Map<String, dynamic> fields) async =>
      PushNotification.fromJson(_decode(await _authed('POST', '/v1/admin/notifications', body: fields)) as Map<String, dynamic>);

  Future<PushNotification> sendNotification(String id) async =>
      PushNotification.fromJson(_decode(await _authed('POST', '/v1/admin/notifications/$id/send')) as Map<String, dynamic>);

  Future<List<AuditEntry>> audit({int limit = 100}) async {
    final b = _decode(await _authed('GET', '/v1/admin/audit', query: {'limit': '$limit'})) as Map<String, dynamic>;
    return [for (final e in b['entries'] as List) AuditEntry.fromJson(Map<String, dynamic>.from(e as Map))];
  }

  void close() => _client.close();
}
