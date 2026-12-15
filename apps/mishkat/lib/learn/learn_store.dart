import 'package:shared_preferences/shared_preferences.dart';

class LearnStore {
  LearnStore(this._p, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final SharedPreferences _p;
  final DateTime Function() _now;

  int best(String topic) => _p.getInt('learn.best.$topic') ?? 0;
  int get answered => _p.getInt('learn.answered') ?? 0;
  int get correct => _p.getInt('learn.correct') ?? 0;
  int get streak => _p.getInt('learn.streak') ?? 0;

  static String _day(DateTime d) => '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  Future<void> record(String topic, int score, int total) async {
    final pct = total == 0 ? 0 : (score * 100 / total).round();
    if (pct > best(topic)) await _p.setInt('learn.best.$topic', pct);
    await _p.setInt('learn.answered', answered + total);
    await _p.setInt('learn.correct', correct + score);
    await addXp(score * 10);
    final today = _day(_now());
    final last = _p.getString('learn.lastDay');
    if (last != today) {
      final y = _day(_now().subtract(const Duration(days: 1)));
      await _p.setInt('learn.streak', last == y ? streak + 1 : 1);
      await _p.setString('learn.lastDay', today);
    }
  }

  // ---- XP, level and daily challenge ----
  int get xp => _p.getInt('learn.xp') ?? 0;
  int get level => xp ~/ 300 + 1;
  int get xpIntoLevel => xp % 300;
  String get _dayKey => _day(_now());
  bool get dailyDone => _p.getInt('learn.daily.$_dayKey') != null;
  int get dailyScore => _p.getInt('learn.daily.$_dayKey') ?? 0;
  int get dailySeed => int.parse(_dayKey);
  int get dailiesCompleted => _p.getKeys().where((k) => k.startsWith('learn.daily.')).length;

  Future<void> addXp(int n) => _p.setInt('learn.xp', xp + n);

  Future<void> recordDaily(int score) async {
    if (dailyDone) return;
    await _p.setInt('learn.daily.$_dayKey', score);
    await addXp(50);
  }
}
