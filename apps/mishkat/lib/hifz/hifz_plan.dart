import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'hifz_store.dart';

/// A daily memorisation plan: one sura, [perDay] new ayat each day. The weekly target is perDay × 7.
class HifzPlan {
  const HifzPlan({required this.sura, required this.perDay});
  final int sura;
  final int perDay;
  int get weeklyTarget => perDay * 7;
}

class HifzPlanStore {
  HifzPlanStore(this.prefs, this.store);
  final SharedPreferences prefs;
  final HifzStore store;
  static const String _key = 'hifz.plan.v1';

  HifzPlan? get plan {
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return HifzPlan(sura: m['sura'] as int, perDay: m['perDay'] as int);
  }

  Future<void> setPlan(int sura, int perDay) =>
      prefs.setString(_key, jsonEncode(<String, int>{'sura': sura, 'perDay': perDay.clamp(1, 30)}));

  Future<void> clear() => prefs.remove(_key);

  /// Ayah numbers of the plan's sura that are not yet memorised, in order.
  List<int> remaining(int ayas) {
    final p = plan;
    if (p == null) return <int>[];
    return <int>[for (var a = 1; a <= ayas; a++) if (!store.isLearned(p.sura * 1000 + a)) a];
  }

  /// Keys still to learn today (quota minus what was already learned today).
  List<int> todayPortion(int ayas) {
    final p = plan;
    if (p == null) return <int>[];
    final left = max(0, p.perDay - store.learnedToday());
    return remaining(ayas).take(left).map((a) => p.sura * 1000 + a).toList();
  }

  /// Whole days needed to finish the sura at the planned pace.
  int daysToFinish(int ayas) {
    final p = plan;
    if (p == null) return 0;
    return (remaining(ayas).length / p.perDay).ceil();
  }
}
