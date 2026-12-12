import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/prayer/prayer_engine.dart';
import 'package:timezone/timezone.dart' as tz;

const engine = PrayerEngine();

CityCatalog catalog() => CityCatalog.parse(File('assets/data/cities.json').readAsStringSync());

City city(CityCatalog c, int id) => c.byId(id)!;

const riyadhId = 108410, makkahId = 104515, nycId = 5128581, londonId = 2643743, cairoId = 360630;

String hm(tz.TZDateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

void main() {
  final cat = catalog();

  group('City catalog (GeoNames, offline)', () {
    test('has thousands of cities and the key ones with Arabic names', () {
      expect(cat.cities.length, greaterThan(7000));
      expect(city(cat, riyadhId).nameAr, 'الرياض');
      expect(city(cat, makkahId).label, 'مكة المكرمة');
      expect(city(cat, cairoId).nameAr, 'القاهرة');
    });

    test('every city time zone resolves in the tz database', () {
      final bad = <String>{};
      for (final c in cat.cities) {
        try {
          locationFor(c.timezone);
        } catch (_) {
          bad.add(c.timezone);
        }
      }
      expect(bad, isEmpty, reason: 'unresolved zones: $bad');
    });

    test('search finds by Arabic (without diacritics) and English', () {
      expect(cat.search('الرياض').first.id, riyadhId);
      expect(cat.search('riyadh').any((c) => c.id == riyadhId), isTrue);
      expect(cat.search('london').any((c) => c.id == londonId), isTrue);
      expect(cat.search('').isEmpty, isTrue);
    });
  });

  group('Prayer times vs independent reference (AlAdhan fixture)', () {
    final fx = jsonDecode(File('test/fixtures/prayer_reference.json').readAsStringSync())
        as Map<String, dynamic>;
    final entries = (fx['entries'] as List).cast<Map<String, dynamic>>();
    const methodMap = <int, CalcMethod>{
      4: CalcMethod.ummAlQura,
      3: CalcMethod.muslimWorldLeague,
      5: CalcMethod.egyptian,
      1: CalcMethod.karachi,
      2: CalcMethod.northAmerica,
    };
    const keys = <PrayerId, String>{
      PrayerId.fajr: 'Fajr',
      PrayerId.sunrise: 'Sunrise',
      PrayerId.dhuhr: 'Dhuhr',
      PrayerId.asr: 'Asr',
      PrayerId.maghrib: 'Maghrib',
      PrayerId.isha: 'Isha',
    };

    test('fixture is non-trivial', () {
      expect(entries.length, greaterThan(40));
    });

    // Only documented difference (docs/PRAYER_VERIFICATION.md): adhan_dart's Asr is up to 3 minutes
    // earlier than both AlAdhan and an independent solar-formula check at 40-52 degrees on 2026-09-23.
    // Everything else, including London Fajr/Isha (twilight-angle rule above 48 degrees), must be <= 2.
    // AlAdhan returned Casablanca times for UTC+0, but Morocco has used UTC+1 all year (except
    // Ramadan) since 2018. Our zone rules (current tz database) give UTC+1; an independent
    // solar-formula check at UTC+1 reproduces our times. So for this city we compare absolute
    // instants, treating the reference clock as UTC+0.
    const referenceClockOffsetMinutes = <String, int>{'Casablanca': 0};

    int tolerance(Map<String, dynamic> e, PrayerId p) {
      final lat = (e['lat'] as num).toDouble().abs();
      if (lat > 40 && p == PrayerId.asr) return 3;
      return 2;
    }

    test('every time within the documented tolerance of the reference', () {
      var worst = 0;
      var within2 = 0;
      final fails = <String>[];
      for (final e in entries) {
        final c = City(
            id: 0, nameAr: '', nameEn: e['city'] as String, country: '',
            lat: (e['lat'] as num).toDouble(), lng: (e['lng'] as num).toDouble(),
            timezone: e['tz'] as String);
        final s = PrayerSettings(
          city: c,
          method: methodMap[e['aladhanMethod']]!,
          school: e['school'] == 1 ? AsrSchool.hanafi : AsrSchool.shafi,
        );
        final d = DateTime.parse(e['date'] as String);
        final day = engine.computeDay(s, d.year, d.month, d.day);
        final ref = e['timings'] as Map<String, dynamic>;
        for (final p in PrayerId.values) {
          final r = (ref[keys[p]] as String).split(':').map(int.parse).toList();
          final mine = day.times[p]!;
          // AlAdhan used UTC+1 on 21 June (old summer-time rule) and UTC+0 on the other dates.
          final override = e['date'] == '2026-06-21' ? null : referenceClockOffsetMinutes[e['city']];
          final mineClock = override == null
              ? mine.hour * 60 + mine.minute
              : (mine.toUtc().hour * 60 + mine.toUtc().minute + override) % 1440;
          var diff = mineClock - (r[0] * 60 + r[1]);
          if (diff > 720) diff -= 1440;
          if (diff < -720) diff += 1440;
          if (diff.abs() > worst) worst = diff.abs();
          if (diff.abs() <= 2) within2++;
          if (diff.abs() > tolerance(e, p)) {
            fails.add('${e['city']} ${e['date']} m${e['aladhanMethod']} s${e['school']} ${keys[p]}: mine ${hm(mine)} ref ${ref[keys[p]]}');
          }
        }
      }
      // ignore: avoid_print
      print('worst difference: $worst min over ${entries.length} entries; '
          'within 2 min: $within2 of ${entries.length * 6} values');
      expect(fails, isEmpty, reason: fails.join('\n'));
    });
  });

  group('Prayer logic', () {
    final riyadh = city(cat, riyadhId);
    final s = PrayerSettings(city: riyadh);
    // 2026-12-12 12:00 UTC == 15:00 Riyadh (UTC+3)
    DateTime riyadhLocal(int h, int m, {int day = 12}) =>
        DateTime.utc(2026, 12, day, h - 3, m);

    test('between Dhuhr and Asr: previous Dhuhr, next Asr, countdown consistent', () {
      final now = riyadhLocal(13, 0);
      final st = engine.status(s, now);
      expect(st.previous, PrayerId.dhuhr);
      expect(st.next, PrayerId.asr);
      expect(st.untilNext + st.sincePrevious, st.nextTime.difference(st.previousTime));
      expect(st.untilNext.isNegative, isFalse);
      expect(st.sincePrevious.isNegative, isFalse);
    });

    test('after Isha the next prayer is tomorrow\'s Fajr', () {
      final st = engine.status(s, riyadhLocal(23, 30));
      expect(st.previous, PrayerId.isha);
      expect(st.next, PrayerId.fajr);
      expect(st.nextTime.day, 13);
    });

    test('before Fajr the previous prayer is yesterday\'s Isha', () {
      final st = engine.status(s, riyadhLocal(2, 0));
      expect(st.previous, PrayerId.isha);
      expect(st.previousTime.day, 11);
      expect(st.next, PrayerId.fajr);
      expect(st.nextTime.day, 12);
    });

    test('exactly at a prayer time that prayer becomes the previous one', () {
      final day = engine.today(s, riyadhLocal(13, 0));
      final asr = day.times[PrayerId.asr]!;
      final st = engine.status(s, asr.toUtc());
      expect(st.previous, PrayerId.asr);
      expect(st.next, PrayerId.maghrib);
    });

    test('five prayers + sunrise are in chronological order', () {
      final d = engine.computeDay(s, 2026, 12, 12);
      final order = PrayerId.values.map((p) => d.times[p]!).toList();
      for (var i = 1; i < order.length; i++) {
        expect(order[i].isAfter(order[i - 1]), isTrue);
      }
    });

    test('city changes the result (Riyadh vs New York vs London)', () {
      final a = engine.computeDay(s, 2026, 12, 12);
      final n = engine.computeDay(PrayerSettings(city: city(cat, nycId)), 2026, 12, 12);
      final l = engine.computeDay(PrayerSettings(city: city(cat, londonId)), 2026, 12, 12);
      expect(hm(a.times[PrayerId.fajr]!), isNot(hm(n.times[PrayerId.fajr]!)));
      expect(hm(n.times[PrayerId.dhuhr]!), isNot(hm(l.times[PrayerId.dhuhr]!)));
      expect(n.times[PrayerId.dhuhr]!.location.name, 'America/New_York');
    });

    test('method changes the result (Fajr angle differs: Umm al-Qura 18.5 vs Egyptian 19.5)', () {
      final u = engine.computeDay(s, 2026, 12, 12);
      final e = engine.computeDay(s.copyWith(method: CalcMethod.egyptian), 2026, 12, 12);
      expect(e.times[PrayerId.fajr]!.isBefore(u.times[PrayerId.fajr]!), isTrue);
    });

    test('Umm al-Qura Isha is 90 minutes after Maghrib', () {
      final d = engine.computeDay(s, 2026, 12, 12);
      final diff = d.times[PrayerId.isha]!.difference(d.times[PrayerId.maghrib]!).inMinutes;
      expect(diff, inInclusiveRange(89, 91));
    });

    test('Asr school: Hanafi is later than the majority view', () {
      final a = engine.computeDay(s, 2026, 12, 12);
      final h = engine.computeDay(s.copyWith(school: AsrSchool.hanafi), 2026, 12, 12);
      expect(h.times[PrayerId.asr]!.isAfter(a.times[PrayerId.asr]!), isTrue);
    });

    test('manual adjustment shifts only that prayer', () {
      final base = engine.computeDay(s, 2026, 12, 12);
      final adj = engine.computeDay(s.copyWith(adjustmentsMinutes: {PrayerId.maghrib: 3}), 2026, 12, 12);
      expect(adj.times[PrayerId.maghrib]!.difference(base.times[PrayerId.maghrib]!).inMinutes, 3);
      expect(adj.times[PrayerId.fajr], base.times[PrayerId.fajr]);
    });

    test('daylight saving: offset changes and Dhuhr moves one hour on the local clock', () {
      final ny = PrayerSettings(city: city(cat, nycId), method: CalcMethod.northAmerica);
      final before = engine.computeDay(ny, 2026, 3, 7); // EST
      final after = engine.computeDay(ny, 2026, 3, 9); // EDT
      expect(before.times[PrayerId.dhuhr]!.timeZoneOffset, const Duration(hours: -5));
      expect(after.times[PrayerId.dhuhr]!.timeZoneOffset, const Duration(hours: -4));
      final dh = (after.times[PrayerId.dhuhr]!.hour * 60 + after.times[PrayerId.dhuhr]!.minute) -
          (before.times[PrayerId.dhuhr]!.hour * 60 + before.times[PrayerId.dhuhr]!.minute);
      // Local clock jumps one hour at the switch; solar noon itself moves only a minute or so.
      expect(dh, inInclusiveRange(55, 65));
    });
  });

  group('Iqama (customizable, never fixed)', () {
    final s = PrayerSettings(city: cat.byId(riyadhId)!);
    test('no iqama configured → no counter', () {
      final now = DateTime.utc(2026, 12, 12, 10, 0);
      final st = engine.status(s, now);
      expect(engine.iqama(st, const IqamaSettings()), isNull);
    });

    test('counts down from the prayer time by the chosen minutes, then ends', () {
      final day = engine.computeDay(s, 2026, 12, 12);
      final dhuhr = day.times[PrayerId.dhuhr]!;
      final iq = const IqamaSettings().set(PrayerId.dhuhr, 20);
      var st = engine.status(s, dhuhr.add(const Duration(minutes: 5)).toUtc());
      var r = engine.iqama(st, iq)!;
      expect(r.prayer, PrayerId.dhuhr);
      expect(r.remaining.inMinutes, inInclusiveRange(14, 15));
      st = engine.status(s, dhuhr.add(const Duration(minutes: 21)).toUtc());
      expect(engine.iqama(st, iq), isNull);
    });

    test('settings accept per-prayer values and removal', () {
      var iq = const IqamaSettings().set(PrayerId.fajr, 25).set(PrayerId.isha, 15);
      expect(iq.of(PrayerId.fajr), 25);
      expect(iq.of(PrayerId.maghrib), isNull);
      iq = iq.set(PrayerId.fajr, null);
      expect(iq.of(PrayerId.fajr), isNull);
      expect(const IqamaSettings().set(PrayerId.asr, 999).of(PrayerId.asr), 120);
    });
  });
}
