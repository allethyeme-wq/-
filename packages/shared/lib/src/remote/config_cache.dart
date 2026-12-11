import 'dart:convert';

import 'api.dart';
import 'remote_config.dart';

/// Persists the last good config so the app works offline.
abstract class ConfigCache {
  Future<RemoteConfigSnapshot?> load();
  Future<void> save(RemoteConfigSnapshot snapshot);
}

class MemoryConfigCache implements ConfigCache {
  RemoteConfigSnapshot? _s;
  @override
  Future<RemoteConfigSnapshot?> load() async => _s;
  @override
  Future<void> save(RemoteConfigSnapshot snapshot) async => _s = snapshot;
}

/// Backs [ConfigCache] with any string key/value store (e.g. shared_preferences).
class StringStoreConfigCache implements ConfigCache {
  StringStoreConfigCache({required this.read, required this.write, this.key = 'remote_config_v1'});

  final Future<String?> Function(String key) read;
  final Future<void> Function(String key, String value) write;
  final String key;

  @override
  Future<RemoteConfigSnapshot?> load() async {
    try {
      final raw = await read(key);
      if (raw == null) return null;
      final j = jsonDecode(raw);
      if (j is! Map<String, dynamic>) return null;
      return RemoteConfigSnapshot.fromJson(j, etag: j['etag'] as String?);
    } catch (_) {
      return null; // corrupt cache is ignored, defaults apply
    }
  }

  @override
  Future<void> save(RemoteConfigSnapshot snapshot) =>
      write(key, jsonEncode({...snapshot.toJson(), 'etag': snapshot.etag}));
}

/// Fetch-with-fallback used by the user app on start and on refresh:
/// fresh server value > cached value > built-in defaults. Never throws.
class RemoteConfigLoader {
  RemoteConfigLoader({required this.fetch, required this.cache});

  final Future<ConfigFetch> Function(String? etag) fetch;
  final ConfigCache cache;

  Future<RemoteConfigSnapshot> load() async {
    final cached = await cache.load();
    try {
      final r = await fetch(cached?.etag);
      if (r.snapshot != null) {
        await cache.save(r.snapshot!);
        return r.snapshot!;
      }
      if (cached != null) return cached; // 304
    } catch (_) {
      // offline or server error: fall through
    }
    return cached ?? RemoteConfigSnapshot(version: 0, updatedAt: '', config: RemoteConfig.defaults());
  }
}
