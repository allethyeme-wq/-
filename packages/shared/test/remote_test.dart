import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

http.Response _json(Object body, [int status = 200, Map<String, String> headers = const {}]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8', ...headers});

Map<String, dynamic> _envelope(RemoteConfig c, {int version = 1}) =>
    {'version': version, 'updatedAt': '2026-12-11T10:00:00.000Z', 'config': c.toJson()};

void main() {
  group('RemoteConfig', () {
    test('defaults enable everything and are stable through JSON', () {
      final c = RemoteConfig.defaults();
      // Adhkar is ON by default but ships with a visible "under shar'i review" notice; the server can turn it off.
      const pending = <String>[];
      for (final s in kRemoteSections) {
        expect(c.sectionEnabled(s), pending.contains(s) ? isFalse : isTrue, reason: s);
      }
      // Reciters have no written permission yet: OFF unless the server enables them.
      const reciters = ['reciterAlafasy', 'reciterSudais', 'reciterMasad'];
      for (final f in kRemoteFeatures) {
        expect(c.featureEnabled(f), reciters.contains(f) ? isFalse : isTrue, reason: f);
      }
      for (final b in kRemoteButtons) {
        expect(c.buttonVisible(b), isTrue);
      }
      expect(c.enabledThemeIds, isNull);
      expect(c.maintenanceEnabled, isFalse);
      expect(RemoteConfig.fromJson(c.toJson()), c);
    });

    test('lenient parsing: garbage, wrong types and unknown keys never throw', () {
      expect(RemoteConfig.fromJson(null), RemoteConfig.defaults());
      expect(RemoteConfig.fromJson('nope'), RemoteConfig.defaults());
      final c = RemoteConfig.fromJson({
        'sections': {'quran': {'enabled': 'yes'}, 'poetry': {'enabled': false}, 'madeUp': {'enabled': false}},
        'features': 5,
        'themes': {'enabled': ['white', 3, 'ramadan']},
        'motion': {'overrides': {'button': 200, 'page': 'slow'}},
        'surprise': true,
      });
      expect(c.sectionEnabled('quran'), isTrue);
      expect(c.sectionEnabled('poetry'), isFalse);
      expect(c.enabledThemeIds, ['white', 'ramadan']);
      expect(c.motionOverrides, {'button': 200});
      expect(c.toJson().containsKey('surprise'), isFalse);
      expect((c.toJson()['sections'] as Map).containsKey('madeUp'), isFalse);
    });

    test('missing/garbled server config never enables a reciter', () {
      for (final src in <Object?>[null, <String, dynamic>{}, {'features': <String, dynamic>{}}, {'features': {'reciterMasad': 'yes'}}, 'junk']) {
        final c = RemoteConfig.fromJson(src);
        expect(c.featureEnabled('reciterAlafasy'), isFalse);
        expect(c.featureEnabled('reciterSudais'), isFalse);
        expect(c.featureEnabled('reciterMasad'), isFalse);
      }
      expect(RemoteConfig.fromJson({'features': {'reciterMasad': true}}).featureEnabled('reciterMasad'), isTrue);
    });

    test('unknown ids read as enabled so older documents do not hide new features', () {
      final c = RemoteConfig.defaults();
      expect(c.sectionEnabled('brandNewSection'), isTrue);
      expect(c.featureEnabled('brandNewFeature'), isTrue);
      expect(c.buttonVisible('new.button'), isTrue);
    });

    test('editors return modified copies and leave the original untouched', () {
      final a = RemoteConfig.defaults();
      final b = a
          .withSection('poetry', false)
          .withFeature('tafsir', false)
          .withButton('quran.play', false)
          .withThemes(['white', 'ramadan'])
          .withText('welcome', 'أهلاً')
          .withDeveloper(name: 'م', whatsappNumber: '966501234567')
          .withMaintenance(enabled: true, message: 'صيانة')
          .withMotionOverride('button', 210);
      expect(a.sectionEnabled('poetry'), isTrue);
      expect(b.sectionEnabled('poetry'), isFalse);
      expect(b.featureEnabled('tafsir'), isFalse);
      expect(b.buttonVisible('quran.play'), isFalse);
      expect(b.enabledThemeIds, ['white', 'ramadan']);
      expect(b.text('welcome'), 'أهلاً');
      expect(b.developerName, 'م');
      expect(b.whatsappNumber, '966501234567');
      expect(b.maintenanceEnabled, isTrue);
      expect(b.maintenanceMessage, 'صيانة');
      expect(b.motionOverrides, {'button': 210});
      expect(b.withText('welcome', null).text('welcome', fallback: 'x'), 'x');
      expect(b.withMotionOverride('button', null).motionOverrides, isEmpty);
      expect(b.withThemes(null).enabledThemeIds, isNull);
      expect(RemoteConfig.fromJson(b.toJson()), b);
    });
  });

  group('PublicApi', () {
    test('fetchConfig parses the envelope and keeps the ETag; 304 is notModified', () async {
      final seen = <http.Request>[];
      final client = MockClient((req) async {
        seen.add(req);
        if (req.headers['If-None-Match'] == '"cfg-3"') return http.Response('', 304);
        return _json(_envelope(RemoteConfig.defaults().withSection('poetry', false), version: 3), 200, {'etag': '"cfg-3"'});
      });
      final api = PublicApi(baseUrl: 'https://api.example.com/', client: client);
      final first = await api.fetchConfig();
      expect(first.notModified, isFalse);
      expect(first.snapshot!.version, 3);
      expect(first.snapshot!.etag, '"cfg-3"');
      expect(first.snapshot!.config.sectionEnabled('poetry'), isFalse);
      expect(seen.single.url.toString(), 'https://api.example.com/v1/config');
      final second = await api.fetchConfig(etag: first.snapshot!.etag);
      expect(second.notModified, isTrue);
    });

    test('fetchMessages sends platform and version and parses the list', () async {
      final client = MockClient((req) async {
        expect(req.url.queryParameters, {'platform': 'ios', 'appVersion': '1.2.0'});
        return _json({
          'messages': [
            {'id': 'a', 'kind': 'message', 'type': 'urgent', 'title': 'T', 'body': 'B', 'imageUrl': '', 'linkUrl': '', 'publishAt': '2026-12-11T00:00:00.000Z', 'expiresAt': null},
          ],
        });
      });
      final list = await PublicApi(baseUrl: 'https://x.test', client: client).fetchMessages(platform: 'ios', appVersion: '1.2.0');
      expect(list.single.title, 'T');
      expect(list.single.type, 'urgent');
    });

    test('errors map to ApiException (server error, network, bad body)', () async {
      final err = PublicApi(baseUrl: 'https://x.test', client: MockClient((_) async => _json({'error': {'code': 'rate_limited', 'message': 'slow down'}}, 429)));
      await expectLater(err.fetchConfig(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 429).having((e) => e.code, 'code', 'rate_limited')));
      final net = PublicApi(baseUrl: 'https://x.test', client: MockClient((_) async => throw http.ClientException('offline')));
      await expectLater(net.fetchConfig(), throwsA(isA<ApiException>().having((e) => e.isNetwork, 'isNetwork', isTrue)));
      final bad = PublicApi(baseUrl: 'https://x.test', client: MockClient((_) async => http.Response('<html>', 200)));
      await expectLater(bad.fetchConfig(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'bad_response')));
    });
  });

  group('RemoteConfigLoader', () {
    RemoteConfigSnapshot snap(int v, {String? etag}) =>
        RemoteConfigSnapshot(version: v, updatedAt: '', config: RemoteConfig.defaults().withSection('poetry', false), etag: etag);

    test('fresh value is returned and cached', () async {
      final cache = MemoryConfigCache();
      final loader = RemoteConfigLoader(fetch: (_) async => ConfigFetch.fresh(snap(5, etag: '"cfg-5"')), cache: cache);
      expect((await loader.load()).version, 5);
      expect((await cache.load())!.version, 5);
    });

    test('offline falls back to the cache, then to safe defaults', () async {
      final cache = MemoryConfigCache();
      final offline = RemoteConfigLoader(fetch: (_) async => throw ApiException(0, 'network', 'offline'), cache: cache);
      final empty = await offline.load();
      expect(empty.version, 0);
      expect(empty.config, RemoteConfig.defaults());
      await cache.save(snap(7));
      expect((await offline.load()).version, 7);
    });

    test('304 returns the cached snapshot and passes the cached ETag', () async {
      final cache = MemoryConfigCache();
      await cache.save(snap(4, etag: '"cfg-4"'));
      String? sent;
      final loader = RemoteConfigLoader(fetch: (e) async { sent = e; return const ConfigFetch.notModified(); }, cache: cache);
      expect((await loader.load()).version, 4);
      expect(sent, '"cfg-4"');
    });

    test('string-store cache round trips and ignores corrupt data', () async {
      final mem = <String, String>{};
      final cache = StringStoreConfigCache(read: (k) async => mem[k], write: (k, v) async => mem[k] = v);
      expect(await cache.load(), isNull);
      await cache.save(snap(9, etag: '"cfg-9"'));
      final back = (await cache.load())!;
      expect(back.version, 9);
      expect(back.etag, '"cfg-9"');
      expect(back.config.sectionEnabled('poetry'), isFalse);
      mem['remote_config_v1'] = '{not json';
      expect(await cache.load(), isNull);
    });
  });

  group('AdminApi', () {
    Map<String, dynamic> loginBody() => {
          'admin': {'id': '1', 'username': 'owner', 'permissions': ['config:read', 'config:write']},
          'tokens': {'accessToken': 'A1', 'accessExpiresAt': 'x', 'refreshToken': 'R1', 'refreshExpiresAt': 'y'},
        };

    test('login stores tokens; requests carry the bearer token', () async {
      final store = MemoryTokenStore();
      final client = MockClient((req) async {
        if (req.url.path == '/v1/admin/auth/login') {
          expect(jsonDecode(req.body), {'username': 'owner', 'password': 'pw'});
          return _json(loginBody());
        }
        expect(req.headers['authorization'], 'Bearer A1');
        return _json(_envelope(RemoteConfig.defaults(), version: 2));
      });
      final api = AdminApi(baseUrl: 'https://x.test', tokens: store, client: client);
      final me = await api.login('owner', 'pw');
      expect(me.username, 'owner');
      expect(me.can('config:write'), isTrue);
      expect(me.can('audit:read'), isFalse);
      expect((await store.read())!.refreshToken, 'R1');
      expect((await api.getConfig()).version, 2);
    });

    test('a 401 triggers one refresh and a retry with the rotated token', () async {
      final store = MemoryTokenStore();
      await store.write(const AdminTokens(accessToken: 'OLD', refreshToken: 'R1'));
      var calls = 0;
      final client = MockClient((req) async {
        if (req.url.path == '/v1/admin/auth/refresh') {
          expect(jsonDecode(req.body)['refreshToken'], 'R1');
          return _json({
            'admin': {'id': '1', 'username': 'owner', 'permissions': []},
            'tokens': {'accessToken': 'NEW', 'accessExpiresAt': 'x', 'refreshToken': 'R2', 'refreshExpiresAt': 'y'},
          });
        }
        calls++;
        if (req.headers['authorization'] == 'Bearer OLD') return _json({'error': {'code': 'token_expired', 'message': 'x'}}, 401);
        return _json(_envelope(RemoteConfig.defaults()));
      });
      final api = AdminApi(baseUrl: 'https://x.test', tokens: store, client: client);
      expect((await api.getConfig()).version, 1);
      expect(calls, 2);
      expect((await store.read())!.accessToken, 'NEW');
      expect((await store.read())!.refreshToken, 'R2');
    });

    test('a dead refresh token clears the session and surfaces 401', () async {
      final store = MemoryTokenStore();
      await store.write(const AdminTokens(accessToken: 'OLD', refreshToken: 'R1'));
      final client = MockClient((_) async => _json({'error': {'code': 'unauthorized', 'message': 'x'}}, 401));
      final api = AdminApi(baseUrl: 'https://x.test', tokens: store, client: client);
      await expectLater(api.getConfig(), throwsA(isA<ApiException>().having((e) => e.isUnauthorized, 'unauthorized', isTrue)));
      expect(await store.read(), isNull);
      expect(await api.restoreSession(), isNull);
    });

    test('putConfig sends baseVersion and surfaces a 409 conflict', () async {
      final store = MemoryTokenStore();
      await store.write(const AdminTokens(accessToken: 'A', refreshToken: 'R'));
      final client = MockClient((req) async {
        final b = jsonDecode(req.body) as Map<String, dynamic>;
        expect(b['baseVersion'], 1);
        expect(b['note'], 'hi');
        expect(req.method, 'PUT');
        return _json({'error': {'code': 'conflict', 'message': 'stale', 'details': {'currentVersion': 2}}}, 409);
      });
      final api = AdminApi(baseUrl: 'https://x.test', tokens: store, client: client);
      await expectLater(
        api.putConfig(RemoteConfig.defaults(), baseVersion: 1, note: 'hi'),
        throwsA(isA<ApiException>().having((e) => e.isConflict, 'conflict', isTrue).having((e) => (e.details as Map)['currentVersion'], 'current', 2)),
      );
    });

    test('logout always clears local tokens, even when the server is unreachable', () async {
      final store = MemoryTokenStore();
      await store.write(const AdminTokens(accessToken: 'A', refreshToken: 'R'));
      final api = AdminApi(baseUrl: 'https://x.test', tokens: store, client: MockClient((_) async => throw http.ClientException('offline')));
      await api.logout();
      expect(await store.read(), isNull);
    });

    test('messages, versions, rollback and audit parse', () async {
      final store = MemoryTokenStore();
      await store.write(const AdminTokens(accessToken: 'A', refreshToken: 'R'));
      final client = MockClient((req) async {
        final p = req.url.path;
        if (p == '/v1/admin/config/versions') {
          return _json({'versions': [{'version': 4, 'createdAt': 'c', 'createdByUsername': 'owner', 'note': 'n', 'rolledBackFrom': 1}]});
        }
        if (p == '/v1/admin/config/rollback') return _json(_envelope(RemoteConfig.defaults(), version: 5));
        if (p == '/v1/admin/audit') {
          return _json({'entries': [{'at': 't', 'adminUsername': 'owner', 'action': 'config.update', 'entity': 'config', 'entityId': '2'}]});
        }
        if (p == '/v1/admin/messages' && req.method == 'POST') {
          return _json({'id': 'm1', 'kind': 'message', 'type': 'info', 'title': jsonDecode(req.body)['title'], 'body': '', 'imageUrl': '', 'linkUrl': '', 'publishAt': 'p', 'expiresAt': null, 'platforms': ['ios'], 'active': true, 'status': 'live'}, 201);
        }
        if (p == '/v1/admin/messages/m1' && req.method == 'DELETE') return http.Response('', 204);
        return _json({'messages': []});
      });
      final api = AdminApi(baseUrl: 'https://x.test', tokens: store, client: client);
      final v = (await api.versions()).single;
      expect(v.version, 4);
      expect(v.rolledBackFrom, 1);
      expect((await api.rollback(1)).version, 5);
      expect((await api.audit()).single.action, 'config.update');
      final m = await api.createMessage({'title': 'مرحبا'});
      expect(m.title, 'مرحبا');
      expect(m.platforms, ['ios']);
      await api.deleteMessage('m1');
      expect(await api.listMessages(), isEmpty);
    });
  });
}
