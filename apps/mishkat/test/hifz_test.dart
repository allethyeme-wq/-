import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/hifz/hifz_page.dart';
import 'package:mishkat_app/hifz/hifz_plan.dart';
import 'package:mishkat_app/hifz/hifz_quiz.dart';
import 'package:mishkat_app/hifz/hifz_reminder.dart';
import 'package:mishkat_app/hifz/hifz_store.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

QuranData _data() => QuranData.parse(
    File('../../packages/quran/assets/data/quran-uthmani.txt').readAsStringSync(), File('../../packages/quran/assets/data/quran-data.xml').readAsStringSync());

void main() {
  final data = _data();
  planAndLogTests();

  test('masks hide words without touching the text', () {
    const t = 'a b c d e';
    expect(hiddenMask(t, HideLevel.none), <bool>[false, false, false, false, false]);
    expect(hiddenMask(t, HideLevel.alternate), <bool>[false, true, false, true, false]);
    expect(hiddenMask(t, HideLevel.lastHalf), <bool>[false, false, false, true, true]);
    expect(hiddenMask(t, HideLevel.all).every((x) => x), isTrue);
  });

  test('Leitner schedule: learn -> due tomorrow; remember moves up; forget resets to box 1', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    var day = DateTime(2026, 12, 15);
    final s = HifzStore(prefs, now: () => day);
    await s.markLearned(112001);
    expect(s.isLearned(112001), isTrue);
    expect(s.due(), isEmpty);
    day = DateTime(2026, 12, 16);
    expect(HifzStore(prefs, now: () => day).due(), <int>[112001]);
    final s2 = HifzStore(prefs, now: () => day);
    await s2.review(112001, remembered: true);
    expect(s2.box(112001), 2);
    day = DateTime(2026, 12, 18); // +2 days: box 2 waits 3 days
    expect(HifzStore(prefs, now: () => day).due(), isEmpty);
    day = DateTime(2026, 12, 19);
    final s3 = HifzStore(prefs, now: () => day);
    expect(s3.due(), <int>[112001]);
    await s3.review(112001, remembered: false);
    expect(s3.box(112001), 1);
    expect(s3.learnedInSura(112), 1);
    await s3.forget(112001);
    expect(s3.learnedCount, 0);
  });

  testWidgets('practice session: hidden words reveal on tap, learned ayat are saved, review is offered next day', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    var day = DateTime(2026, 12, 15);
    Widget app() => MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: HifzPage(prefs: prefs, config: RemoteConfig.defaults(), loader: () async => data, now: () => day)));
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('hifz-learned')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('hifz-start')), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const ValueKey('hifz-start')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('hifz-progress')), findsOneWidget);
    expect(find.byKey(const ValueKey('hidden-1'), skipOffstage: false), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('hidden-1')));
    await t.pump();
    expect(find.byKey(const ValueKey('hidden-1')), findsNothing);
    await t.tap(find.byKey(const ValueKey('hifz-done')));
    await t.pumpAndSettle();
    expect(HifzStore(prefs, now: () => day).isLearned(112001), isTrue);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const ValueKey('hifz-done')));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('hifz-start'), skipOffstage: false), findsOneWidget);
    expect(HifzStore(prefs, now: () => day).learnedInSura(112), 4);
    day = DateTime(2026, 12, 16);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('hifz-review')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('hifz-review')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('hidden-0'), skipOffstage: false), findsOneWidget); // review starts fully hidden
    await t.tap(find.byKey(const ValueKey('hifz-reveal')));
    await t.pump();
    expect(find.byKey(const ValueKey('hidden-0')), findsNothing);
    await t.tap(find.byKey(const ValueKey('hifz-done')));
    await t.pumpAndSettle();
    expect(HifzStore(prefs, now: () => day).box(112001), 2);
  });

  testWidgets('feature switch turns the page off', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(MaterialApp(
        home: HifzPage(prefs: prefs, config: RemoteConfig.defaults().withFeature('memorization', false), loader: () async => data)));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('hifz-off')), findsOneWidget);
  });
}

// ---- batch 2: plans, achievement log, reminder, recitation quiz ----
void planAndLogTests() {
  final data = _data();

  test('plan: today portion respects quota and skips learned ayat; days to finish', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final day = DateTime(2026, 12, 15);
    final s = HifzStore(prefs, now: () => day);
    final plans = HifzPlanStore(prefs, s);
    expect(plans.plan, isNull);
    await plans.setPlan(112, 2);
    expect(plans.plan!.weeklyTarget, 14);
    expect(plans.todayPortion(4), <int>[112001, 112002]);
    expect(plans.daysToFinish(4), 2);
    await s.markLearned(112001);
    expect(plans.todayPortion(4), <int>[112002]); // quota 2, one learned today
    await s.markLearned(112002);
    expect(plans.todayPortion(4), isEmpty); // quota done
    expect(plans.remaining(4), <int>[3, 4]);
    // next day the quota resets
    final plans2 = HifzPlanStore(prefs, HifzStore(prefs, now: () => DateTime(2026, 12, 16)));
    expect(plans2.todayPortion(4), <int>[112003, 112004]);
  });

  test('achievement log and streak', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    var day = DateTime(2026, 12, 15);
    HifzStore st() => HifzStore(prefs, now: () => day);
    await st().markLearned(112001);
    expect(st().streak(), 1);
    day = DateTime(2026, 12, 16);
    await st().review(112001, remembered: true);
    day = DateTime(2026, 12, 17);
    expect(st().streak(), 2); // nothing yet today, yesterday still counts
    await st().recordQuiz(questions: 5, correct: 4);
    final w = st().lastDays(7);
    expect(w.length, 7);
    expect(w.last.quizCorrect, 4);
    expect(w[5].reviewed, 1);
    expect(w[4].learned, 1);
    day = DateTime(2026, 12, 20); // a gap breaks the streak
    expect(st().streak(), 0);
  });

  test('reminder moments are in the future and one per day', () {
    final now = DateTime(2026, 12, 15, 21, 0);
    final m = reminderMoments(now, 20, 0, days: 3);
    expect(m, <DateTime>[DateTime(2026, 12, 16, 20), DateTime(2026, 12, 17, 20), DateTime(2026, 12, 18, 20)]);
    final m2 = reminderMoments(DateTime(2026, 12, 15, 19, 0), 20, 0, days: 2);
    expect(m2.first, DateTime(2026, 12, 15, 20));
  });

  test('recitation question: text untouched, answer present, 4 distinct options, deterministic', () {
    final a = data.ayah(2, 255)!;
    final words = <String>[for (final x in data.ayatOfSura(2)) ...x.text.trim().split(RegExp(r'\s+'))];
    final q = buildRecitationQuestion(a.text, words, 7)!;
    final aw = a.text.trim().split(RegExp(r'\s+'));
    expect(q.shown, aw.sublist(0, q.shown.length));
    expect(q.answer, aw[q.shown.length]);
    expect(q.options.toSet().length, 4);
    final q2 = buildRecitationQuestion(a.text, words, 7)!;
    expect(q2.options, q.options);
    expect(buildRecitationQuestion('a b', words, 1), isNull);
  });

  testWidgets('hifz page: plan, log, reminder and quiz work end to end', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final day = DateTime(2026, 12, 15, 10);
    final rem = _FakeReminder();
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: HifzPage(prefs: prefs, config: RemoteConfig.defaults(), loader: () async => data, now: () => day, reminder: rem))));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('plan-create')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('plan-save')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('plan-target')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('plan-today')));
    await t.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const ValueKey('hifz-done')));
      await t.pumpAndSettle();
    }
    expect(HifzStore(prefs, now: () => day).learnedToday(), 3);
    await t.scrollUntilVisible(find.byKey(const ValueKey('hifz-streak')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const ValueKey('hifz-streak')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('hifz-reminder-switch')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const ValueKey('hifz-reminder-switch')));
    await t.pumpAndSettle();
    expect(rem.scheduled.length, 14);
    expect(HifzReminderSettings.load(prefs).on, isTrue);
    await t.tap(find.byKey(const ValueKey('hifz-reminder-switch')));
    await t.pumpAndSettle();
    expect(rem.cancelled, isTrue);
    await t.scrollUntilVisible(find.byKey(const ValueKey('hifz-quiz')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const ValueKey('hifz-quiz')));
    await t.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await t.tap(find.byKey(const ValueKey('opt-0')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('quiz-next')));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('quiz-score')), findsOneWidget);
    expect(HifzStore(prefs, now: () => day).lastDays(1).single.quizQuestions, 2);
  });
}

class _FakeReminder implements HifzReminderScheduler {
  List<DateTime> scheduled = <DateTime>[];
  bool cancelled = false;
  @override
  Future<void> cancel() async => cancelled = true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> schedule(List<DateTime> moments, String title, String body) async => scheduled = moments;
}
