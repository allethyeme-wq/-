import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mishkat_app/app.dart';
import 'package:mishkat_app/home/app_services.dart';
import 'package:mishkat_app/prayer/location_provider.dart';
import 'package:mishkat_app/prayer/prayer_controller.dart';
import 'package:mishkat_app/prayer/prayer_engine.dart';
import 'package:mishkat_app/prayer/prayer_notifier.dart';
import 'package:mishkat_app/settings/app_preferences.dart';
import 'package:mishkat_app/tasbih/tasbih_store.dart';
import 'package:mishkat_app/remote/remote_controller.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Notifier implements PrayerNotifier {
  int cancels = 0;
  List<PlannedAlert> scheduled = <PlannedAlert>[];
  @override
  Future<bool> permissionGranted() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> reschedule(List<PlannedAlert> a) async => scheduled = a;
  @override
  Future<void> cancelAll() async => cancels++;
}

class _Loc implements LocationProvider {
  @override
  Future<LocationResult> current() async => const LocationResult(LocationOutcome.failed);
}

Widget _app(SharedPreferences raw, RemoteConfig cfg) {
  final catalog = CityCatalog.parse(File('assets/data/cities.json').readAsStringSync());
  return MishkatApp(
    preferences: AppPreferences(raw),
    remoteFactory: (theme) => createRemoteController(
      baseUrl: 'https://api.test',
      theme: theme,
      cache: MemoryConfigCache(),
      appVersion: '0.1.0',
      platform: 'android',
      api: PublicApi(
        baseUrl: 'https://api.test',
        client: MockClient((req) async {
          if (req.url.path == '/v1/config') {
            return http.Response(jsonEncode({'version': 1, 'updatedAt': 't', 'config': cfg.toJson()}), 200,
                headers: {'content-type': 'application/json', 'etag': '"c1"'});
          }
          if (req.url.path == '/v1/messages') {
            return http.Response(jsonEncode({'messages': <Object>[]}), 200,
                headers: {'content-type': 'application/json'});
          }
          return http.Response('{}', 404);
        }),
      ),
    ),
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

void main() {
  Future<SharedPreferences> prefs() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    return SharedPreferences.getInstance();
  }

  testWidgets('default home shows quran, prayer, tasbih, adhkar (reviewed-status notice inside)', (t) async {
    await t.pumpWidget(_app(await prefs(), RemoteConfig.defaults()));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('section-quran')), findsOneWidget);
    expect(find.byKey(const ValueKey('section-prayer')), findsOneWidget);
    expect(find.byKey(const ValueKey('section-tasbih')), findsOneWidget);
    expect(find.byKey(const ValueKey('section-adhkar')), findsOneWidget);
    expect(find.byKey(const ValueKey('section-namesOfAllah')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-next-prayer')), findsOneWidget);
    expect(find.text('مِشكاة — مختبر التصميم'), findsNothing);
  });

  testWidgets('dashboard switches hide and show sections', (t) async {
    final cfg = RemoteConfig.defaults().withSection('prayer', false).withSection('adhkar', true);
    await t.pumpWidget(_app(await prefs(), cfg));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('section-prayer')), findsNothing);
    expect(find.byKey(const ValueKey('home-next-prayer')), findsNothing);
    expect(find.byKey(const ValueKey('section-adhkar')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('section-adhkar')));
    // The shipped adhkar.json is large now: let the real asset read finish (a spinner never "settles").
    for (var i = 0; i < 20 && find.byKey(const ValueKey('chapter-morning-evening')).evaluate().isEmpty; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const ValueKey('chapter-morning-evening')), findsOneWidget);
  });

  testWidgets('settings reach the design lab; hidden buttons disappear', (t) async {
    await t.pumpWidget(_app(await prefs(), RemoteConfig.defaults()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('open-settings')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('set-themes')), findsOneWidget);
    expect(find.byKey(const ValueKey('set-licenses')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('open-lab')), 200);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('open-lab')));
    await t.pumpAndSettle();
    expect(find.text('مِشكاة — مختبر التصميم'), findsOneWidget);
  });

  testWidgets('settings buttons follow the dashboard flags', (t) async {
    final cfg = RemoteConfig.defaults()
        .withButton('settings.themes', false)
        .withButton('settings.licenses', false)
        .withButton('settings.contactDeveloper', false);
    await t.pumpWidget(_app(await prefs(), cfg));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('open-settings')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('set-themes')), findsNothing);
    expect(find.byKey(const ValueKey('set-licenses')), findsNothing);
    expect(find.byKey(const ValueKey('set-contact')), findsNothing);
    expect(find.byKey(const ValueKey('set-motion')), findsOneWidget);
  });

  testWidgets('licences page lists sources and unlicensed reciters as pending', (t) async {
    await t.pumpWidget(_app(await prefs(), RemoteConfig.defaults()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('open-settings')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('set-licenses')));
    await t.pumpAndSettle();
    expect(find.textContaining('Tanzil'), findsWidgets);
    await t.scrollUntilVisible(find.byKey(const ValueKey('license-everyayah.com')), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('بانتظار إذن كتابي'), findsWidgets);
  });

  testWidgets('prayer section opens the prayer page', (t) async {
    await t.pumpWidget(_app(await prefs(), RemoteConfig.defaults()));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('section-prayer')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('next-prayer')), findsOneWidget);
  });
}
