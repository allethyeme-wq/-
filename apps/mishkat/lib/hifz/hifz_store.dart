import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Leitner-style memorisation tracker. Each ayah key (sura*1000+aya) sits in box 1..5;
/// a correct review moves it up and schedules the next review further away, a miss drops it to box 1.
class HifzStore {
  HifzStore(this.prefs, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final SharedPreferences prefs;
  final DateTime Function() _now;
  static const String _key = 'hifz.v1';
  static const List<int> intervalsDays = <int>[0, 1, 3, 7, 14, 30];

  Map<int, _Card> _load() {
    final raw = prefs.getString(_key);
    if (raw == null) return <int, _Card>{};
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return m.map((k, v) => MapEntry(int.parse(k), _Card(v['box'] as int, v['due'] as int)));
  }

  Future<void> _save(Map<int, _Card> c) =>
      prefs.setString(_key, jsonEncode(c.map((k, v) => MapEntry('$k', <String, int>{'box': v.box, 'due': v.due}))));

  int _day(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;
  int get today => _day(_now());

  /// First time the user marks an ayah as memorised: box 1, review tomorrow.
  Future<void> markLearned(int key) async {
    final c = _load();
    c[key] = _Card(1, today + intervalsDays[1]);
    await _save(c);
  }

  Future<void> review(int key, {required bool remembered}) async {
    final c = _load();
    final cur = c[key] ?? _Card(1, today);
    final box = remembered ? (cur.box + 1).clamp(1, 5) : 1;
    c[key] = _Card(box, today + intervalsDays[box]);
    await _save(c);
  }

  Future<void> forget(int key) async {
    final c = _load()..remove(key);
    await _save(c);
  }

  bool isLearned(int key) => _load().containsKey(key);
  int box(int key) => _load()[key]?.box ?? 0;
  int get learnedCount => _load().length;
  int learnedInSura(int sura) => _load().keys.where((k) => k ~/ 1000 == sura).length;

  /// Keys due today or earlier, oldest due first.
  List<int> due() {
    final t = today;
    final e = _load().entries.where((e) => e.value.due <= t).toList()..sort((a, b) => a.value.due.compareTo(b.value.due));
    return e.map((x) => x.key).toList();
  }
}

class _Card {
  const _Card(this.box, this.due);
  final int box;
  final int due;
}

/// How much of an ayah is hidden while practising.
enum HideLevel { none, alternate, lastHalf, all }

/// Splits the (unmodified) ayah text into words and decides which are hidden.
/// The text itself is never altered; only display is masked.
List<bool> hiddenMask(String text, HideLevel level) {
  final n = text.trim().split(RegExp(r'\s+')).length;
  switch (level) {
    case HideLevel.none:
      return List<bool>.filled(n, false);
    case HideLevel.alternate:
      return List<bool>.generate(n, (i) => i.isOdd);
    case HideLevel.lastHalf:
      return List<bool>.generate(n, (i) => i >= (n + 1) ~/ 2);
    case HideLevel.all:
      return List<bool>.filled(n, true);
  }
}
