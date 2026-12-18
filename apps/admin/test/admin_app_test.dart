import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mishkat_admin/admin_app.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

/// In-memory imitation of the backend's admin API (same status codes and shapes).
class FakeBackend {
  FakeBackend({this.permissions = const ['config:read', 'config:write', 'messages:read', 'messages:write', 'audit:read', 'notifications:read', 'notifications:write']});

  final List<String> permissions;
  final List<RemoteConfig> history = [RemoteConfig.defaults()]; // index = version - 1
  final List<Map<String, dynamic>> messages = [];
  final List<Map<String, dynamic>> pushes = [];
  final List<String> requests = [];
  Map<String, dynamic>? lastPut;
  int _id = 0;

  int get version => history.length;

  http.Response _json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});
  http.Response _err(int status, String code, String message, [Object? details]) =>
      _json({'error': {'code': code, 'message': message, if (details != null) 'details': details}}, status);

  Map<String, dynamic> _snap() => {'version': version, 'updatedAt': 't', 'config': history.last.toJson()};

  MockClient get client => MockClient.streaming((req, body) async {
        final text = await utf8.decodeStream(body);
        final res = _handle(req, text.isEmpty ? null : jsonDecode(text));
        return http.StreamedResponse(Stream.value(utf8.encode(res.body)), res.statusCode, headers: res.headers);
      });

  http.Response _handle(http.BaseRequest req, dynamic body) {
    final path = req.url.path;
    requests.add('${req.method} $path');
    if (path == '/v1/admin/auth/login') {
      if (body['username'] == 'owner' && body['password'] == 'Correct-Horse-9-Battery') {
        return _json({
          'admin': {'id': '1', 'username': 'owner', 'permissions': permissions},
          'tokens': {'accessToken': 'A', 'accessExpiresAt': 'x', 'refreshToken': 'R', 'refreshExpiresAt': 'y'},
        });
      }
      return _err(401, 'invalid_credentials', 'Invalid username or password');
    }
    if (req.headers['authorization'] != 'Bearer A') return _err(401, 'invalid_token', 'bad token');
    if (path == '/v1/admin/auth/logout') return http.Response('', 204);
    if (path == '/v1/admin/me') return _json({'admin': {'id': '1', 'username': 'owner', 'permissions': permissions}});
    if (path == '/v1/admin/config' && req.method == 'GET') return _json(_snap());
    if (path == '/v1/admin/config' && req.method == 'PUT') {
      lastPut = Map<String, dynamic>.from(body as Map);
      if (body['baseVersion'] != version) return _err(409, 'conflict', 'stale', {'currentVersion': version});
      history.add(RemoteConfig.fromJson(body['config']));
      return _json({..._snap(), 'unchanged': false});
    }
    if (path == '/v1/admin/config/versions') {
      return _json({
        'versions': [
          for (var v = version; v >= 1; v--) {'version': v, 'createdAt': 'c$v', 'createdByUsername': 'owner', 'note': '', 'rolledBackFrom': null},
        ],
      });
    }
    if (path == '/v1/admin/config/rollback') {
      history.add(history[(body['toVersion'] as int) - 1]);
      return _json(_snap());
    }
    if (path == '/v1/admin/notifications' && req.method == 'GET') {
      return _json({'notifications': pushes, 'devices': {'android': 2, 'ios': 1}});
    }
    if (path == '/v1/admin/notifications' && req.method == 'POST') {
      final n = {'id': 'n${++_id}', 'title': body['title'], 'body': body['body'] ?? '', 'platforms': body['platforms'] ?? [], 'status': 'draft', 'sent': 0, 'failed': 0};
      pushes.add(n);
      return _json(n, 201);
    }
    if (path.startsWith('/v1/admin/notifications/') && path.endsWith('/send')) {
      final n = pushes.firstWhere((x) => x['id'] == path.split('/')[4]);
      n['status'] = 'sent';
      n['sent'] = 3;
      return _json(n, 201);
    }
    if (path == '/v1/admin/messages' && req.method == 'GET') return _json({'messages': messages});
    if (path == '/v1/admin/messages' && req.method == 'POST') {
      final m = {
        'id': 'm${++_id}', 'kind': 'message', 'type': body['type'] ?? 'info', 'title': body['title'], 'body': body['body'] ?? '',
        'imageUrl': '', 'linkUrl': '', 'publishAt': 't', 'expiresAt': null, 'platforms': [], 'active': body['active'] ?? true,
        'status': body['active'] == false ? 'paused' : 'live',
      };
      messages.add(m);
      return _json(m, 201);
    }
    if (path.startsWith('/v1/admin/messages/') && req.method == 'DELETE') {
      messages.removeWhere((m) => m['id'] == path.split('/').last);
      return http.Response('', 204);
    }
    if (path == '/v1/admin/audit') return _json({'entries': []});
    return _err(404, 'not_found', 'Not found');
  }
}

Future<MemoryTokenStore> _boot(WidgetTester tester, FakeBackend be, {bool signedIn = false}) async {
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final store = MemoryTokenStore();
  if (signedIn) await store.write(const AdminTokens(accessToken: 'A', refreshToken: 'R'));
  await tester.pumpWidget(MishkatAdminApp(api: AdminApi(baseUrl: 'https://api.test', tokens: store, client: be.client)));
  await tester.pumpAndSettle();
  return store;
}

Future<void> _login(WidgetTester tester, {String user = 'owner', String pass = 'Correct-Horse-9-Battery'}) async {
  await tester.enterText(find.byKey(const ValueKey('username')), user);
  await tester.enterText(find.byKey(const ValueKey('password')), pass);
  await tester.tap(find.byKey(const ValueKey('login')));
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, String title) async {
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

void main() {
  contentRightsTests();
  testWidgets('no server address configured: clear message, nothing to press', (tester) async {
    await tester.pumpWidget(const MishkatAdminApp());
    await tester.pumpAndSettle();
    expect(find.textContaining('API_BASE_URL'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    final ctx = tester.element(find.byType(Scaffold).first);
    expect(Directionality.of(ctx), TextDirection.rtl);
  });

  testWidgets('wrong password shows an error and stays on the login page; correct one opens the dashboard', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be);
    await _login(tester, pass: 'nope');
    expect(find.text('اسم المستخدم أو كلمة المرور غير صحيحة'), findsOneWidget);
    expect(find.byKey(const ValueKey('login')), findsOneWidget);
    await _login(tester);
    expect(find.text('الأقسام والميزات والأزرار'), findsOneWidget);
    expect(find.textContaining('owner'), findsWidgets);
  });

  testWidgets('a stored session is restored without asking for the password', (tester) async {
    await _boot(tester, FakeBackend(), signedIn: true);
    expect(find.byKey(const ValueKey('login')), findsNothing);
    expect(find.text('الأقسام والميزات والأزرار'), findsOneWidget);
  });

  testWidgets('hiding a section and saving publishes a new version with the right base version', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الأقسام والميزات والأزرار');
    expect(find.byKey(const ValueKey('save')), findsNothing, reason: 'no unsaved changes yet');
    await tester.tap(find.byKey(const ValueKey('section-poetry')));
    await tester.pumpAndSettle();
    expect(find.text('تغييرات غير محفوظة'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    expect(be.version, 2);
    expect(be.lastPut!['baseVersion'], 1);
    expect(be.history.last.sectionEnabled('poetry'), isFalse);
    expect(be.history.last.sectionEnabled('quran'), isTrue);
    expect(find.byKey(const ValueKey('save')), findsNothing, reason: 'bar disappears after save');
  });

  testWidgets('feature and button toggles are saved', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الأقسام والميزات والأزرار');
    await tester.tap(find.byKey(const ValueKey('feature-tafsir')));
    await tester.tap(find.byKey(const ValueKey('button-quran.play')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    expect(be.history.last.featureEnabled('tafsir'), isFalse);
    expect(be.history.last.buttonVisible('quran.play'), isFalse);
    expect(be.history.last.featureEnabled('quizzes'), isTrue);
  });

  testWidgets('discard throws the draft away without calling the server', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الأقسام والميزات والأزرار');
    await tester.tap(find.byKey(const ValueKey('section-poetry')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('discard')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('save')), findsNothing);
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('section-poetry'))).value, isTrue);
    expect(be.requests.where((r) => r.startsWith('PUT')), isEmpty);
  });

  testWidgets('stale base version: conflict message, the user draft is kept, newer server version is loaded', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الأقسام والميزات والأزرار');
    await tester.tap(find.byKey(const ValueKey('section-poetry')));
    await tester.pumpAndSettle();
    be.history.add(RemoteConfig.defaults().withFeature('quizzes', false)); // someone else saved v2
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('error-banner')), findsOneWidget);
    expect(find.textContaining('تم تعديل الإعدادات من مكان آخر'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('section-poetry'))).value, isFalse, reason: 'draft kept');
    // saving again now succeeds on top of the newer version
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    expect(be.version, 3);
    expect(be.lastPut!['baseVersion'], 2);
  });

  testWidgets('themes: restrict to chosen ones; base theme cannot be hidden', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الثيمات والحركة');
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('theme-white'))).onChanged, isNull);
    await tester.tap(find.byKey(const ValueKey('themes-all'))); // turn "all" off
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('theme-ramadan'))); // turn one off
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    final enabled = be.history.last.enabledThemeIds!;
    expect(enabled, contains('white'));
    expect(enabled, isNot(contains('ramadan')));
    expect(enabled.length, kBuiltInThemeSpecs.length - 1);
  });

  testWidgets('motion slider stays within the safe range and can be reset', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الثيمات والحركة');
    final slider = tester.widget<Slider>(find.byKey(const ValueKey('motion-button')));
    expect(slider.min, kDurationButton.minMs.toDouble());
    expect(slider.max, kDurationButton.maxMs.toDouble());
    slider.onChanged!(190);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('motion-reset-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    expect(be.history.last.motionOverrides, {'button': 190});
  });

  testWidgets('texts: add, edit and delete', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'النصوص');
    await tester.tap(find.byKey(const ValueKey('text-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('text-key')), 'home.welcome');
    await tester.enterText(find.byKey(const ValueKey('text-value')), 'أهلاً بك');
    await tester.tap(find.byKey(const ValueKey('text-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('text-home.welcome')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('text-del-update.title')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    expect(be.history.last.text('home.welcome'), 'أهلاً بك');
    expect(be.history.last.texts.containsKey('update.title'), isFalse);
  });

  testWidgets('developer info, maintenance and update fields are saved', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'المطوّر والصيانة والتحديث');
    await tester.enterText(find.byKey(const ValueKey('dev-name')), 'أحمد');
    await tester.enterText(find.byKey(const ValueKey('dev-wa')), '966501234567');
    await tester.tap(find.byKey(const ValueKey('maintenance-enabled')));
    await tester.enterText(find.byKey(const ValueKey('maintenance-message')), 'نعود قريبًا');
    await tester.enterText(find.byKey(const ValueKey('update-min')), '1.0.0');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    final c = be.history.last;
    expect(c.developerName, 'أحمد');
    expect(c.whatsappNumber, '966501234567');
    expect(c.maintenanceEnabled, isTrue);
    expect(c.maintenanceMessage, 'نعود قريبًا');
    expect(c.minSupportedVersion, '1.0.0');
  });

  testWidgets('messages: create, list with status, delete after confirmation', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الرسائل والإعلانات');
    expect(find.text('لا توجد رسائل'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('msg-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('msg-title')), 'تنبيه الصيانة');
    await tester.tap(find.byKey(const ValueKey('msg-save')));
    await tester.pumpAndSettle();
    expect(find.text('تنبيه الصيانة'), findsOneWidget);
    expect(find.textContaining('منشورة'), findsOneWidget);
    expect(be.messages.single['title'], 'تنبيه الصيانة');
    await tester.tap(find.byKey(const ValueKey('message-del-m1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();
    expect(be.messages, isEmpty);
    expect(find.text('لا توجد رسائل'), findsOneWidget);
  });

  testWidgets('notifications: shows device counts, creates a draft, sends only after confirmation', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الإشعارات');
    expect(find.textContaining('Android 2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('push-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('push-title')), 'تذكير');
    await tester.tap(find.byKey(const ValueKey('push-save')));
    await tester.pumpAndSettle();
    expect(be.pushes.single['status'], 'draft');
    await tester.tap(find.byKey(const ValueKey('push-send-n1')));
    await tester.pumpAndSettle();
    expect(be.pushes.single['status'], 'draft', reason: 'not sent before confirming');
    await tester.tap(find.text('إرسال').last);
    await tester.pumpAndSettle();
    expect(be.pushes.single['status'], 'sent');
    expect(find.textContaining('أُرسل: 3'), findsOneWidget);
  });

  testWidgets('versions: rollback after confirmation publishes the old settings as a new version', (tester) async {
    final be = FakeBackend();
    be.history.add(RemoteConfig.defaults().withSection('poetry', false)); // v2
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'النسخ والاسترجاع');
    expect(find.text('النسخة 2 (المنشورة الآن)'), findsOneWidget);
    expect(find.byKey(const ValueKey('rollback-2')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('rollback-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('استرجاع').last);
    await tester.pumpAndSettle();
    expect(be.version, 3);
    expect(be.history.last.sectionEnabled('poetry'), isTrue);
    expect(find.text('النسخة 3 (المنشورة الآن)'), findsOneWidget);
  });

  testWidgets('read-only account: switches disabled, no add buttons, cannot save', (tester) async {
    final be = FakeBackend(permissions: const ['config:read', 'messages:read']);
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'الأقسام والميزات والأزرار');
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('section-poetry'))).onChanged, isNull);
    Navigator.of(tester.element(find.byType(Scaffold).first)).pop();
    await tester.pumpAndSettle();
    await _open(tester, 'الرسائل والإعلانات');
    expect(find.byKey(const ValueKey('msg-add')), findsNothing);
  });

  testWidgets('logout asks for confirmation, clears the stored session and returns to login', (tester) async {
    final be = FakeBackend();
    final store = await _boot(tester, be, signedIn: true);
    await tester.tap(find.byKey(const ValueKey('logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('login')), findsOneWidget);
    expect(await store.read(), isNull);
    expect(be.requests, contains('POST /v1/admin/auth/logout'));
  });

  testWidgets('dead session on a later request sends the user back to login', (tester) async {
    final be = FakeBackend();
    final store = await _boot(tester, be, signedIn: true);
    await store.write(const AdminTokens(accessToken: 'EXPIRED', refreshToken: 'GONE'));
    await _open(tester, 'سجل العمليات');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('login')), findsOneWidget);
  });
}

void contentRightsTests() {
  testWidgets('reciters/content page: reciters are off by default and a switch is saved', (tester) async {
    final be = FakeBackend();
    await _boot(tester, be, signedIn: true);
    await _open(tester, 'القراء والمحتوى والتراخيص');
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('reciter-reciterAlafasy'))).value, isFalse);
    await tester.tap(find.byKey(const ValueKey('reciter-reciterAlafasy')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save')));
    await tester.pumpAndSettle();
    expect(be.history.last.featureEnabled('reciterAlafasy'), isTrue);
    expect(be.history.last.featureEnabled('reciterSudais'), isFalse);
  });
}
