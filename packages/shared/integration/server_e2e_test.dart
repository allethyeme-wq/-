// Real client <-> real server <-> real PostgreSQL.
// Not part of the normal `flutter test` run (lives outside test/). CI starts the
// backend and runs:
//   flutter test integration/server_e2e_test.dart --dart-define=E2E_API=http://127.0.0.1:3912
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

const String api = String.fromEnvironment('E2E_API');
const String password = 'Correct-Horse-9-Battery';

void main() {
  if (api.isEmpty) {
    test('E2E_API not set: skipped', () {}, skip: 'Run with --dart-define=E2E_API=http://host:port');
    return;
  }

  late PublicApi pub;
  late AdminApi admin;
  late MemoryTokenStore tokens;

  setUpAll(() {
    pub = PublicApi(baseUrl: api);
    tokens = MemoryTokenStore();
    admin = AdminApi(baseUrl: api, tokens: tokens);
  });

  test('wrong password is rejected with the generic error', () async {
    await expectLater(
      admin.login('owner', 'Wrong-Password-1'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'invalid_credentials').having((e) => e.status, 'status', 401)),
    );
    expect(await tokens.read(), isNull);
  });

  test('anonymous access to admin endpoints is refused', () async {
    await expectLater(admin.getConfig(), throwsA(isA<ApiException>().having((e) => e.isUnauthorized, 'unauthorized', isTrue)));
  });

  test('admin change reaches the user client; ETag works; rollback reverts it', () async {
    final me = await admin.login('owner', password);
    expect(me.can('config:write'), isTrue);
    expect((await tokens.read())!.accessToken, isNotEmpty);

    final start = await admin.getConfig();
    final before = await pub.fetchConfig();
    expect(before.snapshot!.version, start.version);
    expect(before.snapshot!.config.sectionEnabled('poetry'), isTrue);

    // Admin hides a section, a feature and a button, restricts themes, edits a text and motion, saves.
    final edited = start.config
        .withSection('poetry', false)
        .withFeature('quizzes', false)
        .withButton('quran.play', false)
        .withThemes(['white', 'ramadan'])
        .withText('developer.title', 'عن المطوّر')
        .withMotionOverride('button', 200)
        .withDeveloper(name: 'مطوّر مِشكاة', whatsappNumber: '966501234567', telegramUsername: 'mishkat_dev')
        .withMaintenance(enabled: false, message: 'قريبًا');
    final saved = await admin.putConfig(edited, baseVersion: start.version, note: 'e2e');
    expect(saved.version, start.version + 1);

    // The user app (public API, no auth) sees it.
    final after = await pub.fetchConfig(etag: before.snapshot!.etag);
    expect(after.notModified, isFalse);
    final c = after.snapshot!.config;
    expect(after.snapshot!.version, saved.version);
    expect(c.sectionEnabled('poetry'), isFalse);
    expect(c.sectionEnabled('quran'), isTrue);
    expect(c.featureEnabled('quizzes'), isFalse);
    expect(c.buttonVisible('quran.play'), isFalse);
    expect(c.enabledThemeIds, ['white', 'ramadan']);
    expect(c.text('developer.title'), 'عن المطوّر');
    expect(c.motionOverrides, {'button': 200});
    expect(c.developerName, 'مطوّر مِشكاة');
    expect(c.telegramUsername, 'mishkat_dev');

    // Conditional fetch: unchanged => 304.
    expect((await pub.fetchConfig(etag: after.snapshot!.etag)).notModified, isTrue);

    // The loader (what the app uses) picks it up and caches it.
    final cache = MemoryConfigCache();
    final loaded = await RemoteConfigLoader(fetch: (e) => pub.fetchConfig(etag: e), cache: cache).load();
    expect(loaded.version, saved.version);
    expect((await cache.load())!.config.sectionEnabled('poetry'), isFalse);

    // Stale base => conflict, nothing changes.
    await expectLater(
      admin.putConfig(edited.withSection('tasbih', false), baseVersion: start.version),
      throwsA(isA<ApiException>().having((e) => e.isConflict, 'conflict', isTrue)),
    );

    // Server-side validation: out-of-range motion is refused.
    await expectLater(
      admin.putConfig(edited.withMotionOverride('button', 5), baseVersion: saved.version),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 400)),
    );
    expect((await pub.fetchConfig()).snapshot!.version, saved.version);

    // Rollback to the starting version restores the old behaviour as a NEW version.
    final back = await admin.rollback(start.version);
    expect(back.version, saved.version + 1);
    final reverted = (await pub.fetchConfig()).snapshot!;
    expect(reverted.version, back.version);
    expect(reverted.config.sectionEnabled('poetry'), isTrue);
    expect(reverted.config.featureEnabled('quizzes'), isTrue);
    expect(reverted.config.enabledThemeIds, start.config.enabledThemeIds);

    final versions = await admin.versions();
    expect(versions.first.version, back.version);
    expect(versions.map((v) => v.version), containsAll([start.version, saved.version, back.version]));
    expect(versions.first.rolledBackFrom, start.version);
  });

  test('messages created in the dashboard reach the right users and can be removed', () async {
    final all = await admin.createMessage({'title': 'للجميع', 'body': 'مرحبًا', 'type': 'info'});
    final android = await admin.createMessage({'title': 'أندرويد فقط', 'platforms': ['android'], 'type': 'warning'});
    final paused = await admin.createMessage({'title': 'متوقفة', 'active': false});

    Future<List<String>> titles(String platform) async =>
        (await pub.fetchMessages(platform: platform, appVersion: '1.0.0')).map((m) => m.title).toList();
    expect(await titles('ios'), contains('للجميع'));
    expect(await titles('ios'), isNot(contains('أندرويد فقط')));
    expect(await titles('android'), containsAll(['للجميع', 'أندرويد فقط']));
    expect(await titles('android'), isNot(contains('متوقفة')));

    await admin.updateMessage(paused.id, {'active': true});
    expect(await titles('ios'), contains('متوقفة'));

    for (final m in [all, android, paused]) {
      await admin.deleteMessage(m.id);
    }
    expect(await titles('android'), isEmpty);
  });

  test('audit log lists the actions', () async {
    final actions = (await admin.audit()).map((e) => e.action).toSet();
    expect(actions, containsAll(['config.update', 'config.rollback', 'message.create', 'message.delete']));
  });

  test('logout kills the session on the server', () async {
    final stale = (await tokens.read())!;
    await admin.logout();
    expect(await tokens.read(), isNull);
    final probe = AdminApi(baseUrl: api, tokens: MemoryTokenStore()..write(stale));
    await expectLater(probe.getConfig(), throwsA(isA<ApiException>().having((e) => e.isUnauthorized, 'unauthorized', isTrue)));
  });
}
