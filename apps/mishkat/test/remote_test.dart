import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mishkat_app/app.dart';
import 'package:mishkat_app/remote/app_info.dart';
import 'package:mishkat_app/remote/remote_controller.dart';
import 'package:mishkat_app/settings/app_preferences.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A fake backend: serves whatever config/messages the test sets.
class FakeServer {
  RemoteConfig config = RemoteConfig.defaults();
  int version = 1;
  List<Map<String, dynamic>> messages = <Map<String, dynamic>>[];
  bool offline = false;

  MockClient get client => MockClient((req) async {
        if (offline) throw http.ClientException('offline');
        if (req.url.path == '/v1/config') {
          return http.Response(
            jsonEncode({'version': version, 'updatedAt': 't', 'config': config.toJson()}),
            200,
            headers: {'content-type': 'application/json', 'etag': '"cfg-$version"'},
          );
        }
        if (req.url.path == '/v1/messages') {
          return http.Response(jsonEncode({'messages': messages}), 200, headers: {'content-type': 'application/json'});
        }
        return http.Response('{}', 404);
      });
}

Map<String, dynamic> msg(String id, String title, {String type = 'info', String body = ''}) => {
      'id': id, 'kind': 'message', 'type': type, 'title': title, 'body': body,
      'imageUrl': '', 'linkUrl': '', 'publishAt': 't', 'expiresAt': null,
    };

Future<AppPreferences> _prefs([Map<String, Object> initial = const <String, Object>{}]) async {
  SharedPreferences.setMockInitialValues(initial);
  return AppPreferences(await SharedPreferences.getInstance());
}

Widget _app(AppPreferences prefs, FakeServer server, {String appVersion = '0.1.0', ConfigCache? cache}) {
  return MishkatApp(
    preferences: prefs,
    startOnLab: true,
    remoteFactory: (theme) => createRemoteController(
      baseUrl: 'https://api.test',
      theme: theme,
      cache: cache ?? MemoryConfigCache(),
      appVersion: appVersion,
      platform: 'android',
      api: PublicApi(baseUrl: 'https://api.test', client: server.client),
    ),
  );
}

Color _primary(WidgetTester tester) => Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme.primary;
String _nameOf(String id) => kBuiltInThemeSpecs.firstWhere((t) => t.id == id).nameAr;

void main() {
  test('kAppVersion matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*(\d+\.\d+\.\d+)', multiLine: true).firstMatch(pubspec)!;
    expect(kAppVersion, m.group(1));
  });

  test('compareVersions', () {
    expect(compareVersions('1.2.3', '1.2.3'), 0);
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('0.9.0', '1.0.0'), lessThan(0));
    expect(compareVersions('x', '1.0.0'), isNull);
  });

  testWidgets('no server configured: runs on safe defaults', (tester) async {
    await tester.pumpWidget(MishkatApp(preferences: await _prefs(), startOnLab: true));
    await tester.pumpAndSettle();
    expect(find.text('مِشكاة — مختبر التصميم'), findsOneWidget);
    expect(find.text(_nameOf('ramadan')), findsOneWidget);
  });

  testWidgets('server hides themes: only white + enabled ones remain', (tester) async {
    final server = FakeServer()..config = RemoteConfig.defaults().withThemes(['white', 'ramadan']);
    await tester.pumpWidget(_app(await _prefs(), server));
    await tester.pumpAndSettle();
    expect(find.text(_nameOf('ramadan')), findsOneWidget);
    expect(find.text(_nameOf('ramadan')), findsOneWidget);
    expect(find.text(_nameOf('eid_adha')), findsNothing);
  });

  testWidgets('active theme that gets disabled falls back to the white identity', (tester) async {
    final server = FakeServer()..config = RemoteConfig.defaults().withThemes(['white']);
    await tester.pumpWidget(_app(await _prefs({'theme_id': 'ramadan'}), server));
    await tester.pumpAndSettle();
    expect(_primary(tester), kBuiltInThemeSpecs.first.palette.primary);
  });

  testWidgets('maintenance mode blocks the app and shows the server message', (tester) async {
    final server = FakeServer()
      ..config = RemoteConfig.defaults().withMaintenance(enabled: true, message: 'نعود قريباً').withText('maintenance.title', 'صيانة مجدولة');
    await tester.pumpWidget(_app(await _prefs(), server));
    await tester.pumpAndSettle();
    expect(find.text('صيانة مجدولة'), findsOneWidget);
    expect(find.text('نعود قريباً'), findsOneWidget);
    expect(find.text('مِشكاة — مختبر التصميم'), findsNothing);
  });

  testWidgets('required update blocks; optional update only shows a notice', (tester) async {
    final blocked = FakeServer()
      ..config = RemoteConfig.fromJson({'update': {'latestVersion': '2.0.0', 'minSupportedVersion': '1.0.0', 'url': 'https://example.com/app', 'notes': 'حدّث التطبيق'}});
    await tester.pumpWidget(_app(await _prefs(), blocked));
    await tester.pumpAndSettle();
    expect(find.text('حدّث التطبيق'), findsOneWidget);
    expect(find.text('https://example.com/app'), findsOneWidget);
    expect(find.text('مِشكاة — مختبر التصميم'), findsNothing);

    final optional = FakeServer()
      ..config = RemoteConfig.fromJson({'update': {'latestVersion': '2.0.0', 'minSupportedVersion': '0.1.0', 'url': '', 'notes': 'ميزات جديدة'}});
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(await _prefs(), optional));
    await tester.pumpAndSettle();
    expect(find.text('ميزات جديدة'), findsOneWidget);
    expect(find.text('مِشكاة — مختبر التصميم'), findsOneWidget);
  });

  testWidgets('already on the latest version: no update UI', (tester) async {
    final server = FakeServer()
      ..config = RemoteConfig.fromJson({'update': {'latestVersion': '0.1.0', 'minSupportedVersion': '0.1.0', 'url': '', 'notes': 'x'}});
    await tester.pumpWidget(_app(await _prefs(), server));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('update-available')), findsNothing);
    expect(find.text('مِشكاة — مختبر التصميم'), findsOneWidget);
  });

  testWidgets('announcements appear and can be dismissed', (tester) async {
    final server = FakeServer()..messages = [msg('1', 'تنبيه مهم', type: 'urgent', body: 'نص التنبيه'), msg('2', 'خبر')];
    await tester.pumpWidget(_app(await _prefs(), server));
    await tester.pumpAndSettle();
    expect(find.text('تنبيه مهم'), findsOneWidget);
    expect(find.text('خبر'), findsOneWidget);
    expect(find.text('مِشكاة — مختبر التصميم'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const ValueKey('msg-1')), matching: find.byKey(const ValueKey('dismiss'))));
    await tester.pumpAndSettle();
    expect(find.text('تنبيه مهم'), findsNothing);
    expect(find.text('خبر'), findsOneWidget);
  });

  testWidgets('server motion overrides reach the widgets, clamped to the safe range', (tester) async {
    final server = FakeServer()..config = RemoteConfig.defaults().withMotionOverride('button', 200).withMotionOverride('page', 5000);
    await tester.pumpWidget(_app(await _prefs(), server));
    await tester.pumpAndSettle();
    final m = MishkatMotion.of(tester.element(find.byType(Scaffold).first));
    expect(m.button, const Duration(milliseconds: 200));
    expect(m.page, kDurationPage.clampDuration(5000));
    expect(m.page.inMilliseconds, lessThan(5000));
  });

  testWidgets('offline: cached config is used; with no cache the defaults apply', (tester) async {
    final cache = MemoryConfigCache();
    await cache.save(RemoteConfigSnapshot(version: 3, updatedAt: 't', config: RemoteConfig.defaults().withThemes(['white'])));
    final server = FakeServer()..offline = true;
    await tester.pumpWidget(_app(await _prefs(), server, cache: cache));
    await tester.pumpAndSettle();
    expect(find.text(_nameOf('ramadan')), findsNothing, reason: 'cached restriction still applies offline');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(await _prefs(), server));
    await tester.pumpAndSettle();
    expect(find.text('مِشكاة — مختبر التصميم'), findsOneWidget);
    expect(find.text(_nameOf('ramadan')), findsOneWidget);
  });

  testWidgets('refresh picks up a later server change (e.g. app resumed)', (tester) async {
    final server = FakeServer();
    await tester.pumpWidget(_app(await _prefs(), server));
    await tester.pumpAndSettle();
    expect(find.text(_nameOf('ramadan')), findsOneWidget);
    server.config = RemoteConfig.defaults().withThemes(['white']);
    server.version = 2;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(_nameOf('ramadan')), findsNothing);
  });
}
