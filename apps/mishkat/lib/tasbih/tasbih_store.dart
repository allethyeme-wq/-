import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Electronic tasbih: counter, user-saved adhkar, targets, daily goal and
/// statistics, all stored on the device. No religious text is bundled here:
/// the saved list starts empty and holds only what the user types.
class TasbihStore extends ChangeNotifier {
  TasbihStore(this._prefs, {DateTime Function()? now}) : _now = now ?? DateTime.now {
    _count = _prefs.getInt(_kCount) ?? 0;
    _target = _prefs.getInt(_kTarget) ?? 33;
    _rounds = _prefs.getInt(_kRounds) ?? 0;
    _total = _prefs.getInt(_kTotal) ?? 0;
    _dailyGoal = _prefs.getInt(_kDailyGoal) ?? 0;
    _vibrate = _prefs.getBool(_kVibrate) ?? true;
    _active = _prefs.getString(_kActive);
    _saved = List<String>.of(_prefs.getStringList(_kSaved) ?? const <String>[]);
    if (_active != null && !_saved.contains(_active)) _active = null;
    try {
      final raw = _prefs.getString(_kDays);
      if (raw != null) {
        _days = (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as int));
      }
    } catch (_) {
      _days = <String, int>{};
    }
  }

  static const _kCount = 'tasbih.count';
  static const _kTarget = 'tasbih.target';
  static const _kRounds = 'tasbih.rounds';
  static const _kTotal = 'tasbih.total';
  static const _kDailyGoal = 'tasbih.dailyGoal';
  static const _kVibrate = 'tasbih.vibrate';
  static const _kActive = 'tasbih.active';
  static const _kSaved = 'tasbih.saved';
  static const _kDays = 'tasbih.days';

  final SharedPreferences _prefs;
  final DateTime Function() _now;

  int _count = 0;
  int _target = 33;
  int _rounds = 0;
  int _total = 0;
  int _dailyGoal = 0;
  bool _vibrate = true;
  String? _active;
  List<String> _saved = <String>[];
  Map<String, int> _days = <String, int>{};

  int get count => _count;

  /// 0 = no target (free counting).
  int get target => _target;

  /// Completed target rounds (all time).
  int get rounds => _rounds;
  int get total => _total;
  int get dailyGoal => _dailyGoal;
  bool get vibrate => _vibrate;
  String? get active => _active;
  List<String> get saved => List<String>.unmodifiable(_saved);

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  int get today => _days[dayKey(_now())] ?? 0;

  /// Sum of the last 7 days including today.
  int get week {
    final n = _now();
    var sum = 0;
    for (var i = 0; i < 7; i++) {
      sum += _days[dayKey(DateTime(n.year, n.month, n.day - i))] ?? 0;
    }
    return sum;
  }

  bool get dailyGoalReached => _dailyGoal > 0 && today >= _dailyGoal;

  /// Counts one tap. Returns true when this tap completes a round of [target].
  Future<bool> tap() async {
    if (_target > 0 && _count >= _target) _count = 0;
    _count++;
    _total++;
    final k = dayKey(_now());
    _days[k] = (_days[k] ?? 0) + 1;
    var completed = false;
    if (_target > 0 && _count == _target) {
      _rounds++;
      completed = true;
    }
    _pruneDays();
    notifyListeners();
    await _persist();
    return completed;
  }

  void _pruneDays() {
    if (_days.length <= 400) return;
    final keys = _days.keys.toList()..sort();
    for (final k in keys.take(_days.length - 400)) {
      _days.remove(k);
    }
  }

  Future<void> reset() async {
    _count = 0;
    notifyListeners();
    await _prefs.setInt(_kCount, 0);
  }

  Future<void> setTarget(int t) async {
    _target = t.clamp(0, 100000);
    if (_target > 0 && _count > _target) _count = _target;
    notifyListeners();
    await _persist();
  }

  Future<void> setDailyGoal(int g) async {
    _dailyGoal = g.clamp(0, 1000000);
    notifyListeners();
    await _prefs.setInt(_kDailyGoal, _dailyGoal);
  }

  Future<void> setVibrate(bool v) async {
    _vibrate = v;
    notifyListeners();
    await _prefs.setBool(_kVibrate, v);
  }

  /// Saves a dhikr typed by the user. Returns false if empty/duplicate/too long.
  Future<bool> addDhikr(String text) async {
    final t = text.trim();
    if (t.isEmpty || t.length > 120 || _saved.contains(t) || _saved.length >= 50) return false;
    _saved.add(t);
    notifyListeners();
    await _prefs.setStringList(_kSaved, _saved);
    return true;
  }

  Future<void> removeDhikr(String text) async {
    _saved.remove(text);
    if (_active == text) {
      _active = null;
      await _prefs.remove(_kActive);
    }
    notifyListeners();
    await _prefs.setStringList(_kSaved, _saved);
  }

  Future<void> select(String? text) async {
    _active = (text != null && _saved.contains(text)) ? text : null;
    notifyListeners();
    if (_active == null) {
      await _prefs.remove(_kActive);
    } else {
      await _prefs.setString(_kActive, _active!);
    }
  }

  Future<void> _persist() async {
    await _prefs.setInt(_kCount, _count);
    await _prefs.setInt(_kTarget, _target);
    await _prefs.setInt(_kRounds, _rounds);
    await _prefs.setInt(_kTotal, _total);
    await _prefs.setString(_kDays, jsonEncode(_days));
  }
}
