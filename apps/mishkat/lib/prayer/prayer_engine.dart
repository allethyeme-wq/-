import 'dart:convert';
import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart' as a;
import 'package:mishkat_quran/mishkat_quran.dart' show QuranData;
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The five obligatory prayers plus sunrise (shown in the table, never "next prayer").
enum PrayerId { fajr, sunrise, dhuhr, asr, maghrib, isha }

const List<PrayerId> kFivePrayers = <PrayerId>[
  PrayerId.fajr, PrayerId.dhuhr, PrayerId.asr, PrayerId.maghrib, PrayerId.isha,
];

const Map<PrayerId, String> kPrayerNames = <PrayerId, String>{
  PrayerId.fajr: 'الفجر',
  PrayerId.sunrise: 'الشروق',
  PrayerId.dhuhr: 'الظهر',
  PrayerId.asr: 'العصر',
  PrayerId.maghrib: 'المغرب',
  PrayerId.isha: 'العشاء',
};

class City {
  const City({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.country,
    required this.lat,
    required this.lng,
    required this.timezone,
  });
  final int id;
  final String nameAr;
  final String nameEn;
  final String country;
  final double lat;
  final double lng;
  final String timezone;

  /// Arabic name when GeoNames has one, otherwise the English name.
  String get label => nameAr.isNotEmpty ? nameAr : nameEn;
}

/// Bundled city list (GeoNames, CC BY 4.0). Works offline.
class CityCatalog {
  CityCatalog(this.cities);
  final List<City> cities;

  /// Columns: [geonameId, nameAr, nameEn, country, lat, lng, ianaTimezone].
  factory CityCatalog.parse(String json) {
    final rows = jsonDecode(json) as List<dynamic>;
    return CityCatalog(<City>[
      for (final r in rows.cast<List<dynamic>>())
        City(
          id: r[0] as int,
          nameAr: r[1] as String,
          nameEn: r[2] as String,
          country: r[3] as String,
          lat: (r[4] as num).toDouble(),
          lng: (r[5] as num).toDouble(),
          timezone: r[6] as String,
        ),
    ]);
  }

  City? byId(int id) {
    for (final c in cities) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Closest catalog city to a coordinate (great-circle distance) and the distance in km.
  (City, double) nearest(double lat, double lng) {
    City? best;
    var bestD = double.infinity;
    for (final c in cities) {
      final d = distanceKm(lat, lng, c.lat, c.lng);
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
    return (best!, bestD);
  }

  /// Arabic (diacritics-insensitive) or English substring search; list is
  /// ordered by population so big cities come first.
  List<City> search(String query, {int limit = 30}) {
    final q = query.trim();
    if (q.isEmpty) return const <City>[];
    final qa = QuranData.normalize(q);
    final qe = q.toLowerCase();
    final out = <City>[];
    for (final c in cities) {
      if ((c.nameAr.isNotEmpty && QuranData.normalize(c.nameAr).contains(qa)) ||
          c.nameEn.toLowerCase().contains(qe)) {
        out.add(c);
        if (out.length >= limit) break;
      }
    }
    return out;
  }
}

enum CalcMethod {
  ummAlQura('أم القرى (مكة المكرمة)'),
  muslimWorldLeague('رابطة العالم الإسلامي'),
  egyptian('الهيئة المصرية العامة للمساحة'),
  karachi('جامعة العلوم الإسلامية بكراتشي'),
  northAmerica('أمريكا الشمالية (ISNA)'),
  dubai('دبي'),
  kuwait('الكويت'),
  qatar('قطر'),
  singapore('سنغافورة'),
  turkiye('تركيا (الشؤون الدينية)'),
  tehran('طهران'),
  moonsighting('لجنة رؤية الهلال');

  const CalcMethod(this.label);
  final String label;

  a.CalculationParameters params() {
    switch (this) {
      case CalcMethod.ummAlQura:
        return a.CalculationMethodParameters.ummAlQura();
      case CalcMethod.muslimWorldLeague:
        return a.CalculationMethodParameters.muslimWorldLeague();
      case CalcMethod.egyptian:
        return a.CalculationMethodParameters.egyptian();
      case CalcMethod.karachi:
        return a.CalculationMethodParameters.karachi();
      case CalcMethod.northAmerica:
        return a.CalculationMethodParameters.northAmerica();
      case CalcMethod.dubai:
        return a.CalculationMethodParameters.dubai();
      case CalcMethod.kuwait:
        return a.CalculationMethodParameters.kuwait();
      case CalcMethod.qatar:
        return a.CalculationMethodParameters.qatar();
      case CalcMethod.singapore:
        return a.CalculationMethodParameters.singapore();
      case CalcMethod.turkiye:
        return a.CalculationMethodParameters.turkiye();
      case CalcMethod.tehran:
        return a.CalculationMethodParameters.tehran();
      case CalcMethod.moonsighting:
        return a.CalculationMethodParameters.moonsightingCommittee();
    }
  }
}

/// Distance between two coordinates in km (haversine).
double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(h.toDouble()));
}

/// How Fajr/Isha are limited in high latitudes. Different conventions give
/// different (all legitimate) times; the default follows the twilight angle
/// above 48 degrees, which matches common practice and the AlAdhan reference.
enum HighLatMode {
  auto('تلقائي (الزاوية فوق ٤٨°)'),
  seventhOfNight('سُبع الليل'),
  middleOfNight('منتصف الليل');

  const HighLatMode(this.label);
  final String label;
}

enum AsrSchool {
  shafi('الجمهور (شافعي/مالكي/حنبلي)'),
  hanafi('الحنفي');

  const AsrSchool(this.label);
  final String label;
}

/// User choices that determine the times.
class PrayerSettings {
  const PrayerSettings({
    required this.city,
    this.method = CalcMethod.ummAlQura,
    this.school = AsrSchool.shafi,
    this.highLat = HighLatMode.auto,
    this.adjustmentsMinutes = const <PrayerId, int>{},
  });
  final City city;
  final CalcMethod method;
  final AsrSchool school;
  final HighLatMode highLat;

  /// Manual correction in minutes per prayer (can be negative).
  final Map<PrayerId, int> adjustmentsMinutes;

  PrayerSettings copyWith({
    City? city,
    CalcMethod? method,
    AsrSchool? school,
    HighLatMode? highLat,
    Map<PrayerId, int>? adjustmentsMinutes,
  }) =>
      PrayerSettings(
        city: city ?? this.city,
        method: method ?? this.method,
        school: school ?? this.school,
        highLat: highLat ?? this.highLat,
        adjustmentsMinutes: adjustmentsMinutes ?? this.adjustmentsMinutes,
      );
}

/// Iqama delay per prayer, in minutes. Nothing is fixed: a prayer without a
/// value has no iqama counter.
class IqamaSettings {
  const IqamaSettings([this.minutes = const <PrayerId, int>{}]);
  final Map<PrayerId, int> minutes;

  int? of(PrayerId p) {
    final m = minutes[p];
    return (m == null || m <= 0) ? null : m;
  }

  IqamaSettings set(PrayerId p, int? m) {
    final next = Map<PrayerId, int>.of(minutes);
    if (m == null || m <= 0) {
      next.remove(p);
    } else {
      next[p] = m.clamp(1, 120);
    }
    return IqamaSettings(next);
  }
}

class PrayerDay {
  const PrayerDay(this.year, this.month, this.day, this.times);
  final int year;
  final int month;
  final int day;
  final Map<PrayerId, tz.TZDateTime> times;
}

class PrayerStatus {
  const PrayerStatus({
    required this.previous,
    required this.previousTime,
    required this.next,
    required this.nextTime,
    required this.now,
  });
  final PrayerId previous;
  final tz.TZDateTime previousTime;
  final PrayerId next;
  final tz.TZDateTime nextTime;
  final tz.TZDateTime now;

  Duration get untilNext => nextTime.difference(now);
  Duration get sincePrevious => now.difference(previousTime);
}

/// Time left to the iqama of the prayer that just started (null when no iqama
/// is configured for it or it has passed).
class IqamaStatus {
  const IqamaStatus(this.prayer, this.iqamaTime, this.remaining);
  final PrayerId prayer;
  final tz.TZDateTime iqamaTime;
  final Duration remaining;
}

const Map<String, String> _tzAliases = <String, String>{
  'Europe/Kyiv': 'Europe/Kiev',
  'Asia/Kolkata': 'Asia/Calcutta',
  'Asia/Yangon': 'Asia/Rangoon',
  'America/Ciudad_Juarez': 'America/Denver',
};

bool _tzReady = false;

tz.Location locationFor(String name) {
  if (!_tzReady) {
    tzdata.initializeTimeZones();
    _tzReady = true;
  }
  try {
    return tz.getLocation(name);
  } catch (_) {
    final alias = _tzAliases[name];
    if (alias != null) return tz.getLocation(alias);
    rethrow;
  }
}

class PrayerEngine {
  const PrayerEngine();

  PrayerDay computeDay(PrayerSettings s, int year, int month, int day) {
    final norm = DateTime(year, month, day); // accepts overflowing days (e.g. 32 Dec)
    year = norm.year;
    month = norm.month;
    day = norm.day;
    final loc = locationFor(s.city.timezone);
    final coords = a.Coordinates(s.city.lat, s.city.lng);
    final params = s.method.params();
    params.madhab = s.school == AsrSchool.hanafi ? a.Madhab.hanafi : a.Madhab.shafi;
    switch (s.highLat) {
      case HighLatMode.auto:
        params.highLatitudeRule = s.city.lat.abs() > 48
            ? a.HighLatitudeRule.twilightAngle
            : a.HighLatitudeRule.recommended(coords);
      case HighLatMode.seventhOfNight:
        params.highLatitudeRule = a.HighLatitudeRule.seventhOfTheNight;
      case HighLatMode.middleOfNight:
        params.highLatitudeRule = a.HighLatitudeRule.middleOfTheNight;
    }
    const map = <PrayerId, a.Prayer>{
      PrayerId.fajr: a.Prayer.fajr,
      PrayerId.sunrise: a.Prayer.sunrise,
      PrayerId.dhuhr: a.Prayer.dhuhr,
      PrayerId.asr: a.Prayer.asr,
      PrayerId.maghrib: a.Prayer.maghrib,
      PrayerId.isha: a.Prayer.isha,
    };
    s.adjustmentsMinutes.forEach((p, m) => params.adjustments[map[p]!] = m);
    final pt = a.PrayerTimes(
      coordinates: coords,
      date: DateTime(year, month, day, 12),
      calculationParameters: params,
      precision: true,
    );
    final utc = <PrayerId, DateTime>{
      PrayerId.fajr: pt.fajr,
      PrayerId.sunrise: pt.sunrise,
      PrayerId.dhuhr: pt.dhuhr,
      PrayerId.asr: pt.asr,
      PrayerId.maghrib: pt.maghrib,
      PrayerId.isha: pt.isha,
    };
    return PrayerDay(year, month, day, <PrayerId, tz.TZDateTime>{
      for (final e in utc.entries) e.key: tz.TZDateTime.from(e.value, loc),
    });
  }

  /// Day containing [now] in the city's own time zone.
  PrayerDay today(PrayerSettings s, DateTime now) {
    final l = tz.TZDateTime.from(now.toUtc(), locationFor(s.city.timezone));
    return computeDay(s, l.year, l.month, l.day);
  }

  /// Previous / next prayer around [now]; after Isha the next is tomorrow's
  /// Fajr, before Fajr the previous is yesterday's Isha.
  PrayerStatus status(PrayerSettings s, DateTime now) {
    final loc = locationFor(s.city.timezone);
    final n = tz.TZDateTime.from(now.toUtc(), loc);
    final events = <MapEntry<PrayerId, tz.TZDateTime>>[];
    for (final off in <int>[-1, 0, 1]) {
      final d = tz.TZDateTime(loc, n.year, n.month, n.day + off);
      final day = computeDay(s, d.year, d.month, d.day);
      for (final p in kFivePrayers) {
        events.add(MapEntry<PrayerId, tz.TZDateTime>(p, day.times[p]!));
      }
    }
    events.sort((x, y) => x.value.compareTo(y.value));
    var idx = events.indexWhere((e) => e.value.isAfter(n));
    if (idx <= 0) idx = idx == 0 ? 1 : events.length - 1;
    final prev = events[idx - 1];
    final next = events[idx];
    return PrayerStatus(
      previous: prev.key,
      previousTime: prev.value,
      next: next.key,
      nextTime: next.value,
      now: n,
    );
  }

  /// Countdown to the iqama of the prayer that most recently started.
  IqamaStatus? iqama(PrayerStatus st, IqamaSettings iq) {
    final m = iq.of(st.previous);
    if (m == null) return null;
    final t = st.previousTime.add(Duration(minutes: m));
    final remaining = t.difference(st.now);
    if (remaining.isNegative || remaining == Duration.zero) return null;
    return IqamaStatus(st.previous, t, remaining);
  }
}
