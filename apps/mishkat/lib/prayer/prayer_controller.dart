import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer_engine.dart';

const int kDefaultCityId = 108410; // Riyadh (GeoNames id); the user changes it freely.

/// One scheduled reminder.
class PlannedAlert {
  const PlannedAlert({
    required this.id,
    required this.prayer,
    required this.atUtc,
    required this.isLead,
    required this.title,
    required this.body,
  });
  final int id;
  final PrayerId prayer;
  final DateTime atUtc;
  final bool isLead;
  final String title;
  final String body;
}

/// Pure planner: which reminders to schedule for the next [days] days.
List<PlannedAlert> planAlerts(
  PrayerSettings s,
  Set<PrayerId> enabled,
  int leadMinutes,
  DateTime now, {
  int days = 7,
  PrayerEngine engine = const PrayerEngine(),
}) {
  final out = <PlannedAlert>[];
  final loc = locationFor(s.city.timezone);
  final base = engine.today(s, now);
  for (var d = 0; d < days; d++) {
    final day = engine.computeDay(s, base.year, base.month, base.day + d);
    // normalise a day overflow (e.g. 32 Dec) through TZDateTime
    for (final p in enabled) {
      final t = day.times[p]!;
      final key = (t.year * 10000 + t.month * 100 + t.day) * 100 + p.index * 10;
      if (t.toUtc().isAfter(now.toUtc())) {
        out.add(PlannedAlert(
          id: key,
          prayer: p,
          atUtc: t.toUtc(),
          isLead: false,
          title: 'حان الآن موعد صلاة ${kPrayerNames[p]}',
          body: s.city.label,
        ));
      }
      if (leadMinutes > 0) {
        final lead = t.subtract(Duration(minutes: leadMinutes));
        if (lead.toUtc().isAfter(now.toUtc())) {
          out.add(PlannedAlert(
            id: key + 1,
            prayer: p,
            atUtc: lead.toUtc(),
            isLead: true,
            title: 'بعد $leadMinutes دقيقة: صلاة ${kPrayerNames[p]}',
            body: s.city.label,
          ));
        }
      }
    }
  }
  assert(loc.name.isNotEmpty);
  out.sort((a, b) => a.atUtc.compareTo(b.atUtc));
  return out;
}

/// Prayer settings + persistence (city, method, school, adjustments, iqama, alerts).
class PrayerController extends ChangeNotifier {
  PrayerController({
    required SharedPreferences prefs,
    required this.catalog,
    this.engine = const PrayerEngine(),
    DateTime Function()? now,
  })  : _prefs = prefs,
        now = now ?? DateTime.now {
    final city = _readCustomCity(prefs) ??
        catalog.byId(prefs.getInt(_kCity) ?? kDefaultCityId) ??
        catalog.cities.first;
    final method = CalcMethod.values.where((m) => m.name == prefs.getString(_kMethod)).firstOrNull ??
        CalcMethod.ummAlQura;
    final school = AsrSchool.values.where((m) => m.name == prefs.getString(_kSchool)).firstOrNull ??
        AsrSchool.shafi;
    _settings = PrayerSettings(
      city: city,
      method: method,
      school: school,
      highLat: HighLatMode.values.where((m) => m.name == prefs.getString(_kHighLat)).firstOrNull ??
          HighLatMode.auto,
      adjustmentsMinutes: _readMap(_kAdj),
    );
    _iqama = IqamaSettings(_readMap(_kIqama));
    _alerts = {
      for (final n in prefs.getStringList(_kAlerts) ?? const <String>[])
        ...PrayerId.values.where((p) => p.name == n && kFivePrayers.contains(p)),
    };
    _lead = (prefs.getInt(_kLead) ?? 0).clamp(0, 60);
  }

  static const _kCity = 'prayer.city';
  static const _kMethod = 'prayer.method';
  static const _kSchool = 'prayer.school';
  static const _kAdj = 'prayer.adjust';
  static const _kIqama = 'prayer.iqama';
  static const _kAlerts = 'prayer.alerts';
  static const _kLead = 'prayer.lead';
  static const _kHighLat = 'prayer.highlat';
  static const _kCustom = 'prayer.customCity';

  /// City id used for a GPS-derived location (not in the catalog).
  static const int customCityId = -1;

  static City? _readCustomCity(SharedPreferences p) {
    final raw = p.getString(_kCustom);
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return City(
        id: customCityId,
        nameAr: m['name'] as String,
        nameEn: m['name'] as String,
        country: m['cc'] as String,
        lat: (m['lat'] as num).toDouble(),
        lng: (m['lng'] as num).toDouble(),
        timezone: m['tz'] as String,
      );
    } catch (_) {
      return null;
    }
  }

  final SharedPreferences _prefs;
  final CityCatalog catalog;
  final PrayerEngine engine;
  final DateTime Function() now;

  late PrayerSettings _settings;
  late IqamaSettings _iqama;
  late Set<PrayerId> _alerts;
  late int _lead;

  PrayerSettings get settings => _settings;
  IqamaSettings get iqama => _iqama;
  Set<PrayerId> get alertsOn => Set<PrayerId>.unmodifiable(_alerts);
  int get leadMinutes => _lead;

  Map<PrayerId, int> _readMap(String k) {
    try {
      final raw = _prefs.getString(k);
      if (raw == null) return <PrayerId, int>{};
      return {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          for (final p in PrayerId.values.where((p) => p.name == e.key)) p: e.value as int,
      };
    } catch (_) {
      return <PrayerId, int>{};
    }
  }

  Future<void> _writeMap(String k, Map<PrayerId, int> m) =>
      _prefs.setString(k, jsonEncode({for (final e in m.entries) e.key.name: e.value}));

  PrayerStatus status() => engine.status(_settings, now());
  PrayerDay today() => engine.today(_settings, now());
  IqamaStatus? iqamaStatus() => engine.iqama(status(), _iqama);

  Future<void> setCity(City c) async {
    _settings = _settings.copyWith(city: c);
    notifyListeners();
    await _prefs.remove(_kCustom);
    await _prefs.setInt(_kCity, c.id);
  }

  /// Uses exact GPS coordinates; the time zone comes from the nearest catalog city.
  /// Returns the nearest city and its distance.
  Future<(City, double)> setLocation(double lat, double lng) async {
    final (near, km) = catalog.nearest(lat, lng);
    final label = 'موقعي الحالي (قرب ${near.label})';
    final c = City(
        id: customCityId, nameAr: label, nameEn: label, country: near.country,
        lat: double.parse(lat.toStringAsFixed(4)), lng: double.parse(lng.toStringAsFixed(4)), timezone: near.timezone);
    _settings = _settings.copyWith(city: c);
    notifyListeners();
    await _prefs.setString(_kCustom, jsonEncode({'name': label, 'cc': c.country, 'lat': c.lat, 'lng': c.lng, 'tz': c.timezone}));
    return (near, km);
  }

  Future<void> setHighLat(HighLatMode m) async {
    _settings = _settings.copyWith(highLat: m);
    notifyListeners();
    await _prefs.setString(_kHighLat, m.name);
  }

  Future<void> setMethod(CalcMethod m) async {
    _settings = _settings.copyWith(method: m);
    notifyListeners();
    await _prefs.setString(_kMethod, m.name);
  }

  Future<void> setSchool(AsrSchool s) async {
    _settings = _settings.copyWith(school: s);
    notifyListeners();
    await _prefs.setString(_kSchool, s.name);
  }

  Future<void> setAdjustment(PrayerId p, int minutes) async {
    final m = Map<PrayerId, int>.of(_settings.adjustmentsMinutes);
    if (minutes == 0) {
      m.remove(p);
    } else {
      m[p] = minutes.clamp(-30, 30);
    }
    _settings = _settings.copyWith(adjustmentsMinutes: m);
    notifyListeners();
    await _writeMap(_kAdj, m);
  }

  /// null / 0 = no iqama counter for this prayer.
  Future<void> setIqama(PrayerId p, int? minutes) async {
    _iqama = _iqama.set(p, minutes);
    notifyListeners();
    await _writeMap(_kIqama, _iqama.minutes);
  }

  Future<void> toggleAlert(PrayerId p, bool on) async {
    if (!kFivePrayers.contains(p)) return;
    on ? _alerts.add(p) : _alerts.remove(p);
    notifyListeners();
    await _prefs.setStringList(_kAlerts, _alerts.map((e) => e.name).toList());
  }

  Future<void> setLead(int minutes) async {
    _lead = minutes.clamp(0, 60);
    notifyListeners();
    await _prefs.setInt(_kLead, _lead);
  }

  List<PlannedAlert> plan({int days = 7}) =>
      planAlerts(_settings, _alerts, _lead, now(), days: days, engine: engine);
}
