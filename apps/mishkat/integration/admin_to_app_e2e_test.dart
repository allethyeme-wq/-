// Dashboard → real backend → the REAL user app UI.
//   flutter test integration/admin_to_app_e2e_test.dart --dart-define=E2E_API=http://127.0.0.1:3912
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/app.dart';
import 'package:mishkat_app/home/app_services.dart';
import 'package:mishkat_app/prayer/location_provider.dart';
import 'package:mishkat_app/prayer/prayer_controller.dart';
import 'package:mishkat_app/prayer/prayer_engine.dart';
import 'package:mishkat_app/prayer/prayer_notifier.dart';
import 'package:mishkat_app/remote/remote_controller.dart';
import 'package:mishkat_app/settings/app_preferences.dart';
import 'package:mishkat_app/tasbih/tasbih_store.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String api = String.fromEnvironment('E2E_API');

class _Notifier implements PrayerNotifier {
  @override
  Future<bool> permissionGranted() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> reschedule(List<PlannedAlert> a) async {}
  @override
  Future<void> cancelAll() async {}
}

class _Loc implements LocationProvider {
  @override
  Future<LocationResult> current() async => const LocationResult(LocationOutcome.failed);
}

Widget _userApp(SharedPreferences raw) {
  final catalog = CityCatalog.parse(File('assets/data/cities.json').readAsStringSync());
  return MishkatApp(
    preferences: AppPreferences(raw),
    remoteFactory: (theme) => createRemoteController(
        baseUrl: api, theme: theme, cache: MemoryConfigCache(), appVersion: '0.1.0', platform: 'android', api: PublicApi(baseUrl: api)),
    servicesFactory: (enabled) async {
      final prayer = PrayerController(prefs: raw, catalog: catalog, now: () => DateTime.utc(2026, 12, 13, 12));
      return AppServices(
        prayer: prayer,
        tasbih: TasbihStore(raw),
        scheduler: AlertScheduler(controller: prayer, notifier: _Notifier(), featureEnabled: enabled, ios: false),
        location: _Loc(),
      );
    },
  );
}

/// Real sockets need real time: alternate real delays with frame pumps.
Future<void> _settleReal(WidgetTester t, {int rounds = 25}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  if (api.isEmpty) {
    test('E2E_API not set: skipped', () {}, skip: 'Run with --dart-define=E2E_API=http://host:port');
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // allow real sockets inside widget tests

  testWidgets('what the admin changes in the dashboard shows up in the user app', (t) async {
    final admin = AdminApi(baseUrl: api, tokens: MemoryTokenStore());
    // Real sockets only complete in the real zone: every admin call goes through runAsync.
    Future<R> real<R>(Future<R> Function() f) async => (await t.runAsync(f)) as R;
    await real(() => admin.login('owner', 'Correct-Horse-9-Battery'));
    final start = await real(admin.getConfig);
    String? messageId;
    try {
      // 1. Baseline: the user app shows the default sections.
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await t.pumpWidget(_userApp(await SharedPreferences.getInstance()));
      await _settleReal(t);
      expect(find.byKey(const ValueKey('section-tasbih')), findsOneWidget);
      expect(find.byKey(const ValueKey('section-learn')), findsOneWidget);

      // 2. Admin hides two sections, a settings button, retitles a text and publishes a message.
      final edited = start.config.withSection('tasbih', false).withSection('learn', false).withButton('settings.licenses', false).withText('developer.title', 'عن المطوّر (من الإدارة)');
      await real(() => admin.putConfig(edited, baseVersion: start.version, note: 'app e2e'));
      final msg = await real(() => admin.createMessage(<String, dynamic>{'title': 'إعلان من الإدارة', 'body': 'يظهر في التطبيق', 'type': 'info'}));
      messageId = msg.id;

      // 3. A fresh app start (what a user sees when opening the app) reflects all of it.
      await t.pumpWidget(const SizedBox());
      // ignore: invalid_use_of_visible_for_testing_member
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await t.pumpWidget(_userApp(await SharedPreferences.getInstance()));
      await _settleReal(t);
      expect(find.byKey(const ValueKey('section-tasbih')), findsNothing);
      expect(find.byKey(const ValueKey('section-learn')), findsNothing);
      expect(find.byKey(const ValueKey('section-quran')), findsOneWidget);
      expect(find.text('إعلان من الإدارة'), findsOneWidget);

      await t.tap(find.byKey(const ValueKey('open-settings')));
      await _settleReal(t, rounds: 8);
      expect(find.text('عن المطوّر (من الإدارة)'), findsOneWidget);
      expect(find.byKey(const ValueKey('set-licenses')), findsNothing);
    } finally {
      if (messageId != null) await real(() => admin.deleteMessage(messageId!));
      final now = await real(admin.getConfig);
      await real(() => admin.putConfig(start.config, baseVersion: now.version, note: 'app e2e restore'));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30)); // flush HTTP keep-alive timers created in the fake zone
    }
  });
}
