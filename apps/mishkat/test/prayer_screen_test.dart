import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/prayer/location_provider.dart';
import 'package:mishkat_app/prayer/prayer_controller.dart';
import 'package:mishkat_app/prayer/prayer_notifier.dart';
import 'package:mishkat_app/prayer/prayer_engine.dart';
import 'package:mishkat_app/prayer/prayer_page.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

CityCatalog catalog() => CityCatalog.parse(File('assets/data/cities.json').readAsStringSync());

Future<PrayerController> make(DateTime Function() now, [Map<String, Object> init = const {}]) async {
  SharedPreferences.setMockInitialValues(init);
  return PrayerController(prefs: await SharedPreferences.getInstance(), catalog: catalog(), now: now);
}

class FakeNotifier implements PrayerNotifier {
  FakeNotifier({this.granted = true, this.grantsOnRequest = true});
  bool granted;
  bool grantsOnRequest;
  int requests = 0;
  int cancels = 0;
  List<PlannedAlert> scheduled = <PlannedAlert>[];
  @override
  Future<bool> permissionGranted() async => granted;
  @override
  Future<bool> requestPermission() async {
    requests++;
    granted = grantsOnRequest;
    return granted;
  }

  @override
  Future<void> reschedule(List<PlannedAlert> alerts) async => scheduled = alerts;
  @override
  Future<void> cancelAll() async {
    cancels++;
    scheduled = <PlannedAlert>[];
  }
}

class FakeLocation implements LocationProvider {
  FakeLocation(this.result);
  LocationResult result;
  @override
  Future<LocationResult> current() async => result;
}

AlertScheduler schedulerFor(PrayerController c, FakeNotifier n, {bool feature = true, bool ios = false}) =>
    AlertScheduler(controller: c, notifier: n, featureEnabled: () => feature, ios: ios);

// 2026-12-13 12:00 UTC == 15:00 in Riyadh
DateTime fixedNow() => DateTime.utc(2026, 12, 13, 12);

Future<void> reveal(WidgetTester t, Key k) async {
  await t.scrollUntilVisible(find.byKey(k), 120,
      scrollable: find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first);
  await t.pump();
}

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
        expect(find.byKey(ValueKey('time-${p.name}'), skipOffstage: false), findsOneWidget);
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
      await reveal(t, const ValueKey('alert-fajr'));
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

  group('Device scheduling (fake OS backend)', () {
    test('feature off or nothing enabled → everything cancelled, nothing scheduled', () async {
      final c = await make(fixedNow);
      final n = FakeNotifier();
      await c.toggleAlert(PrayerId.fajr, true);
      final off = schedulerFor(c, n, feature: false);
      await off.sync();
      expect(n.scheduled, isEmpty);
      expect(off.lastNote, contains('لوحة التحكم'));
      await c.toggleAlert(PrayerId.fajr, false);
      await schedulerFor(c, n).sync();
      expect(n.scheduled, isEmpty);
    });

    test('permission denied → nothing scheduled, user told why; enable() keeps it off', () async {
      final c = await make(fixedNow);
      final n = FakeNotifier(granted: false, grantsOnRequest: false);
      final sch = schedulerFor(c, n);
      expect(await sch.enable(PrayerId.fajr), isFalse);
      expect(n.requests, 1);
      expect(c.alertsOn, isEmpty);
      expect(n.scheduled, isEmpty);
      expect(sch.lastNote, contains('الإشعارات'));
    });

    test('permission granted on request → alert enabled and scheduled', () async {
      final c = await make(fixedNow);
      final n = FakeNotifier(granted: false, grantsOnRequest: true);
      final sch = schedulerFor(c, n);
      expect(await sch.enable(PrayerId.maghrib), isTrue);
      expect(c.alertsOn, {PrayerId.maghrib});
      expect(n.scheduled, isNotEmpty);
      expect(n.scheduled.every((a) => a.prayer == PrayerId.maghrib), isTrue);
    });

    test('permission revoked later → next sync cancels everything', () async {
      final c = await make(fixedNow);
      final n = FakeNotifier();
      final sch = schedulerFor(c, n);
      await sch.enable(PrayerId.fajr);
      expect(n.scheduled, isNotEmpty);
      n.granted = false;
      await sch.sync();
      expect(n.scheduled, isEmpty);
    });

    test('iOS is capped at 60 pending reminders over 7 days; Android schedules 14 days', () async {
      final c = await make(fixedNow);
      for (final p in kFivePrayers) {
        await c.toggleAlert(p, true);
      }
      await c.setLead(10);
      final ios = FakeNotifier();
      await schedulerFor(c, ios, ios: true).sync();
      expect(ios.scheduled.length, 60);
      final and = FakeNotifier();
      await schedulerFor(c, and).sync();
      expect(and.scheduled.length, greaterThan(100));
      final last = and.scheduled.last.atUtc;
      expect(last.difference(fixedNow()).inDays, greaterThanOrEqualTo(13));
    });

    test('after a device restart the same schedule is rebuilt from stored settings', () async {
      final c = await make(fixedNow);
      await c.toggleAlert(PrayerId.asr, true);
      await c.toggleAlert(PrayerId.isha, true);
      await c.setLead(5);
      final before = c.plan(days: 7).map((a) => '${a.id}@${a.atUtc.toIso8601String()}').toList();
      final c2 = PrayerController(prefs: await SharedPreferences.getInstance(), catalog: c.catalog, now: fixedNow);
      final n = FakeNotifier();
      await schedulerFor(c2, n).sync();
      expect(n.scheduled.take(before.length ~/ 2).isNotEmpty, isTrue);
      expect(c2.plan(days: 7).map((a) => '${a.id}@${a.atUtc.toIso8601String()}').toList(), before);
    });

    test('device time zone is irrelevant: instants are absolute and come from the city zone', () async {
      final c = await make(fixedNow);
      await c.toggleAlert(PrayerId.dhuhr, true);
      final a = c.plan(days: 2).first; // today's Dhuhr has passed at 15:00
      // Same instant expressed in another zone's wall clock gives the identical plan.
      final c2 = PrayerController(
          prefs: await SharedPreferences.getInstance(),
          catalog: c.catalog,
          now: () => fixedNow().toLocal());
      expect(c2.plan(days: 2).first.atUtc, a.atUtc);
    });

    test('daylight saving: alerts stay anchored to the sun (24h apart in UTC) across the spring switch', () async {
      final c = await make(() => DateTime.utc(2026, 3, 7, 12));
      await c.setCity(c.catalog.byId(5128581)!);
      await c.setMethod(CalcMethod.northAmerica);
      await c.toggleAlert(PrayerId.dhuhr, true);
      final plan = c.plan(days: 3); // Mar 7, 8 (DST starts 02:00), 9
      final sat = plan.firstWhere((a) => a.atUtc.day == 7 || a.atUtc.day == 7 + 0);
      final sun = plan.firstWhere((a) => a.atUtc.isAfter(sat.atUtc));
      final gap = sun.atUtc.difference(sat.atUtc);
      // Solar noon does not jump with the clock change: the instants are ~24h apart even though
      // the wall clock moves one hour (covered by the engine test on offsets).
      expect(gap.inMinutes, inInclusiveRange(24 * 60 - 3, 24 * 60 + 3));
    });

    test('adjusting prayer times shifts the scheduled alert by the same minutes', () async {
      final c = await make(fixedNow);
      await c.toggleAlert(PrayerId.maghrib, true);
      final base = c.plan(days: 1).first.atUtc;
      await c.setAdjustment(PrayerId.maghrib, 4);
      expect(c.plan(days: 1).first.atUtc.difference(base).inMinutes, 4);
    });
  });

  group('Optional GPS location', () {
    test('catalog.nearest finds Makkah for Kaaba coordinates, distance small', () async {
      final c = await make(fixedNow);
      final (city, km) = c.catalog.nearest(21.4225, 39.8262);
      expect(city.id, 104515);
      expect(km, lessThan(10));
    });

    test('setLocation stores exact coordinates with the nearest city zone and survives restart', () async {
      final c = await make(fixedNow);
      final (near, _) = await c.setLocation(24.9, 46.8);
      expect(c.settings.city.id, PrayerController.customCityId);
      expect(c.settings.city.timezone, near.timezone);
      expect(c.settings.city.lat, 24.9);
      final c2 = PrayerController(prefs: await SharedPreferences.getInstance(), catalog: c.catalog, now: fixedNow);
      expect(c2.settings.city.id, PrayerController.customCityId);
      expect(c2.settings.city.lng, 46.8);
      await c2.setCity(c.catalog.byId(5128581)!); // manual choice replaces GPS
      final c3 = PrayerController(prefs: await SharedPreferences.getInstance(), catalog: c.catalog, now: fixedNow);
      expect(c3.settings.city.id, 5128581);
    });

    test('app works with no location at all (default city, valid times)', () async {
      final c = await make(fixedNow);
      expect(c.settings.city.id, kDefaultCityId);
      expect(c.today().times.length, 6);
    });

    testWidgets('GPS denied → message, city unchanged; granted → location city used', (t) async {
      final c = (await t.runAsync(() => make(fixedNow)))!;
      final loc = FakeLocation(const LocationResult(LocationOutcome.denied));
      await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: PrayerPage(controller: c, config: RemoteConfig.defaults(), location: loc)),
      ));
      await t.tap(find.byKey(const ValueKey('use-gps')));
      await t.pump();
      expect(find.byKey(const ValueKey('gps-msg')), findsOneWidget);
      expect(c.settings.city.id, kDefaultCityId);
      loc.result = const LocationResult(LocationOutcome.ok, lat: 21.4, lng: 39.8);
      await t.tap(find.byKey(const ValueKey('use-gps')));
      await t.pump();
      expect(c.settings.city.id, PrayerController.customCityId);
      expect(t.widget<Text>(find.byKey(const ValueKey('city-label'))).data, contains('موقعي'));
    });

    testWidgets('no GPS provider → no GPS button, manual city still works', (t) async {
      final c = (await t.runAsync(() => make(fixedNow)))!;
      await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: PrayerPage(controller: c, config: RemoteConfig.defaults())),
      ));
      expect(find.byKey(const ValueKey('use-gps')), findsNothing);
      expect(find.byKey(const ValueKey('pick-city')), findsOneWidget);
    });
  });

  group('Alert switch with the scheduler on screen', () {
    testWidgets('permission refused → switch stays off with an explanation', (t) async {
      final c = (await t.runAsync(() => make(fixedNow)))!;
      final n = FakeNotifier(granted: false, grantsOnRequest: false);
      await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: PrayerPage(controller: c, config: RemoteConfig.defaults(), scheduler: schedulerFor(c, n))),
      ));
      await t.tap(find.byKey(const ValueKey('open-prayer-settings')));
      await t.pumpAndSettle();
      await reveal(t, const ValueKey('alert-fajr'));
      await t.tap(find.byKey(const ValueKey('alert-fajr')));
      await t.pumpAndSettle();
      expect(c.alertsOn, isEmpty);
      expect(find.textContaining('لم يُمنح إذن الإشعارات'), findsOneWidget);
    });

    testWidgets('permission granted → alert on and OS schedule filled; method change reschedules', (t) async {
      final c = (await t.runAsync(() => make(fixedNow)))!;
      final n = FakeNotifier();
      await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: PrayerPage(controller: c, config: RemoteConfig.defaults(), scheduler: schedulerFor(c, n))),
      ));
      await t.tap(find.byKey(const ValueKey('open-prayer-settings')));
      await t.pumpAndSettle();
      await reveal(t, const ValueKey('alert-fajr'));
      await t.tap(find.byKey(const ValueKey('alert-fajr')));
      await t.pumpAndSettle();
      expect(c.alertsOn, {PrayerId.fajr});
      final first = n.scheduled.first.atUtc;
      await c.setMethod(CalcMethod.egyptian);
      await schedulerFor(c, n).sync();
      expect(n.scheduled.first.atUtc, isNot(first));
    });
  });

  group('High-latitude mode', () {
    test('London Fajr differs between twilight-angle (auto) and seventh-of-night', () async {
      final c = await make(fixedNow);
      final london = c.catalog.byId(2643743)!;
      const e = PrayerEngine();
      final auto = e.computeDay(PrayerSettings(city: london, method: CalcMethod.muslimWorldLeague), 2026, 9, 23);
      final seventh = e.computeDay(
          PrayerSettings(city: london, method: CalcMethod.muslimWorldLeague, highLat: HighLatMode.seventhOfNight),
          2026, 9, 23);
      expect(auto.times[PrayerId.fajr]!.isBefore(seventh.times[PrayerId.fajr]!), isTrue);
    });
  });
}
