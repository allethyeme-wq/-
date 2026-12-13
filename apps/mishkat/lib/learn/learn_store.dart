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
    final today = _day(_now());
    final last = _p.getString('learn.lastDay');
    if (last != today) {
      final y = _day(_now().subtract(const Duration(days: 1)));
      await _p.setInt('learn.streak', last == y ? streak + 1 : 1);
      await _p.setString('learn.lastDay', today);
    }
  }
}
