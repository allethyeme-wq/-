import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/prayer/prayer_controller.dart';
import 'package:mishkat_app/prayer/prayer_engine.dart';
import 'package:mishkat_app/prayer/prayer_page.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

CityCatalog catalog() => CityCatalog.parse(File('assets/data/cities.json').readAsStringSync());

Future<PrayerController> make(DateTime Function() now, [Map<String, Object> init = const {}]) async {
  SharedPreferences.setMockInitialValues(init);
  return PrayerController(prefs: await SharedPreferences.getInstance(), catalog: catalog(), now: now);
}

// 2026-12-13 12:00 UTC == 15:00 in Riyadh
DateTime fixedNow() => DateTime.utc(2026, 12, 13, 12);

void main() {
  group('PrayerController persistence', () {
    test('defaults: Riyadh, Umm al-Qura, majority Asr, no iqama, no alerts', () async {
      final c = await make(fixedNow);
      expect(c.settings.city.id, kDefaultCityId);
      expect(c.settings.method, CalcMethod.ummAlQura);
      expect(c.settings.school, AsrSchool.shafi);
      expect(c.iqama.minutes, isEmpty);
      expect(c.alertsOn, isEmpty);
      expect(c.leadMinutes, 0);
    });

    test('city, method, school, adjustment, iqama, alerts survive a restart', () async {
      final c = await make(fixedNow);
      final nyc = c.catalog.byId(5128581)!;
      await c.setCity(nyc);
      await c.setMethod(CalcMethod.northAmerica);
      await c.setSchool(AsrSchool.hanafi);
      await c.setAdjustment(PrayerId.maghrib, 2);
      await c.setIqama(PrayerId.fajr, 25);
      await c.toggleAlert(PrayerId.asr, true);
      await c.toggleAlert(PrayerId.sunrise, true); // ignored: not one of the five
      await c.setLead(10);
      final c2 = PrayerController(prefs: await SharedPreferences.getInstance(), catalog: c.catalog, now: fixedNow);
      expect(c2.settings.city.id, 5128581);
      expect(c2.settings.method, CalcMethod.northAmerica);
      expect(c2.settings.school, AsrSchool.hanafi);
      expect(c2.settings.adjustmentsMinutes[PrayerId.maghrib], 2);
      expect(c2.iqama.of(PrayerId.fajr), 25);
      expect(c2.alertsOn, {PrayerId.asr});
      expect(c2.leadMinutes, 10);
    });

    test('corrupt stored values fall back to defaults', () async {
      final c = await make(fixedNow, {'prayer.method': 'nope', 'prayer.iqama': '{bad', 'prayer.city': 1});
      expect(c.settings.method, CalcMethod.ummAlQura);
      expect(c.iqama.minutes, isEmpty);
      expect(c.settings.city, isNotNull);
    });
  });

  group('Alert planner', () {
    test('7 days x enabled prayers, all in the future and sorted', () async {
      final c = await make(fixedNow);
      await c.toggleAlert(PrayerId.fajr, true);
      await c.toggleAlert(PrayerId.maghrib, true);
      final plan = c.plan();
      expect(plan.length, inInclusiveRange(13, 14)); // today's fajr already passed at 15:00
      expect(plan.every((a) => a.atUtc.isAfter(fixedNow())), isTrue);
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i].atUtc.isBefore(plan[i - 1].atUtc), isFalse);
      }
      expect(plan.map((a) => a.id).toSet().length, plan.length);
      expect(plan.first.prayer, PrayerId.maghrib); // next event after 15:00
      expect(plan.first.title, contains('المغرب'));
    });

    test('lead reminders are scheduled before the prayer time', () async {
      final c = await make(fixedNow);
      await c.toggleAlert(PrayerId.maghrib, true);
      await c.setLead(15);
      final plan = c.plan(days: 1);
      expect(plan.length, 2);
      expect(plan[0].isLead, isTrue);
      expect(plan[1].atUtc.difference(plan[0].atUtc), const Duration(minutes: 15));
    });

    test('nothing enabled → empty plan; disabled prayers never appear', () async {
      final c = await make(fixedNow);
      expect(c.plan(), isEmpty);
      await c.toggleAlert(PrayerId.isha, true);
      expect(c.plan().every((a) => a.prayer == PrayerId.isha), isTrue);
    });

    test('plan follows the selected city (alert times change)', () async {
      final c = await make(fixedNow);
      await c.toggleAlert(PrayerId.dhuhr, true);
      final riyadh = c.plan(days: 2).first.atUtc;
      await c.setCity(c.catalog.byId(5128581)!);
      expect(c.plan(days: 2).first.atUtc, isNot(riyadh));
    });

    test('plan across a month/year boundary stays valid', () async {
      final c = await make(() => DateTime.utc(2026, 12, 29, 12));
      await c.toggleAlert(PrayerId.fajr, true);
      final plan = c.plan();
      expect(plan.length, 6); // today's Fajr (29 Dec) has passed at 15:00 → 30 Dec .. 4 Jan
      expect(plan.first.atUtc.day, 30);
      expect(plan.last.atUtc.year, 2027);
    });
  });

  group('PrayerPage', () {
    Future<PrayerController> boot(WidgetTester t, {DateTime Function()? now, RemoteConfig? cfg}) async {
      final c = (await t.runAsync(() => make(now ?? fixedNow)))!;
      await t.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: PrayerPage(controller: c, config: cfg ?? RemoteConfig.defaults()),
        ),
      ));
      await t.pump();
      return c;
    }

    testWidgets('shows next prayer, countdown and time since the previous prayer', (t) async {
      await boot(t);
      expect(t.widget<Text>(find.byKey(const ValueKey('next-prayer'))).data, 'المغرب');
      expect(find.textContaining('متبقٍ'), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const ValueKey('since-previous'))).data, contains('العصر'));
      for (final p in PrayerId.values) {
        expect(find.byKey(ValueKey('time-${p.name}')), findsOneWidget);
      }
    });

    testWidgets('no iqama counter unless the user sets one', (t) async {
      final c = await boot(t, now: () => DateTime.utc(2026, 12, 13, 8, 56)); // ~11:56 Riyadh: just after Dhuhr?
      expect(find.byKey(const ValueKey('iqama-countdown')), findsNothing);
      final st = c.status();
      await c.setIqama(st.previous, 60);
      await t.pump();
      expect(find.byKey(const ValueKey('iqama-countdown')), findsOneWidget);
      await c.setIqama(st.previous, null);
      await t.pump();
      expect(find.byKey(const ValueKey('iqama-countdown')), findsNothing);
    });

    testWidgets('choosing another city changes the displayed times', (t) async {
      await boot(t);
      final before = t.widget<Text>(find.byKey(const ValueKey('time-dhuhr'))).data;
      await t.tap(find.byKey(const ValueKey('pick-city')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('city-search')), 'new york');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('city-5128581')));
      await t.pumpAndSettle();
      expect(t.widget<Text>(find.byKey(const ValueKey('city-label'))).data, isNot('الرياض'));
      expect(t.widget<Text>(find.byKey(const ValueKey('time-dhuhr'))).data, isNot(before));
    });

    testWidgets('changing the calculation method changes Fajr', (t) async {
      final c = await boot(t);
      final before = t.widget<Text>(find.byKey(const ValueKey('time-fajr'))).data;
      await c.setMethod(CalcMethod.egyptian);
      await t.pump();
      expect(t.widget<Text>(find.byKey(const ValueKey('time-fajr'))).data, isNot(before));
    });

    testWidgets('settings sheet edits iqama and alerts; alerts hidden when the feature is off', (t) async {
      final c = await boot(t);
      await t.tap(find.byKey(const ValueKey('open-prayer-settings')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('iqama-fajr-plus')));
      await t.pump();
      expect(c.iqama.of(PrayerId.fajr), 1);
      await t.tap(find.byKey(const ValueKey('alert-fajr')));
      await t.pump();
      expect(c.alertsOn, contains(PrayerId.fajr));
    });

    testWidgets('prayerNotifications=false hides the alerts section', (t) async {
      await boot(t, cfg: RemoteConfig.defaults().withFeature('prayerNotifications', false));
      await t.tap(find.byKey(const ValueKey('open-prayer-settings')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('alert-fajr')), findsNothing);
      expect(find.byKey(const ValueKey('iqama-fajr-plus')), findsOneWidget);
    });
  });
}
