import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/learn/learn_page.dart';
import 'package:mishkat_app/learn/learn_store.dart';
import 'package:mishkat_app/learn/quiz_engine.dart';
import 'package:mishkat_app/names/names_page.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

QuranData _data() => QuranData.parse(
    File('../../packages/quran/assets/data/quran-uthmani.txt').readAsStringSync(), File('../../packages/quran/assets/data/quran-data.xml').readAsStringSync());
List<QuranName> _names() => parseNames(File('assets/data/names_99.json').readAsStringSync());

void main() {
  final data = _data();
  final names = _names();

  test('every generated question is internally consistent and checkable against the data', () {
    final qs = QuizEngine(data, names, seed: 7).build(LearnTopic.mixed, 200);
    expect(qs.length, greaterThan(150));
    for (final q in qs) {
      expect(q.options.toSet().length, q.options.length, reason: q.prompt);
      expect(q.correct, inInclusiveRange(0, q.options.length - 1));
      expect(q.options.length, greaterThanOrEqualTo(2));
      if (q.prompt.startsWith('كم عدد آيات سورة')) {
        final s = data.suras.firstWhere((x) => q.prompt.contains('سورة ${x.name}؟'));
        expect(q.options[q.correct], '${s.ayas}');
      }
      if (q.prompt.startsWith('سورة ') && q.prompt.endsWith('مكية أم مدنية؟')) {
        final s = data.suras.firstWhere((x) => q.prompt == 'سورة ${x.name}: مكية أم مدنية؟');
        expect(q.options[q.correct], s.isMeccan ? 'مكية' : 'مدنية');
      }
    }
  });

  test('ayah-to-sura answers match the actual verse text', () {
    final eng = QuizEngine(data, names, seed: 3);
    for (var i = 0; i < 60; i++) {
      final q = eng.ayahSura();
      if (!q.prompt.startsWith('في أي سورة')) continue;
      final text = q.prompt.split('﴿')[1].split('﴾')[0];
      final hits = data.ayat.where((a) => a.text == text && data.suras[a.sura - 1].name == q.options[q.correct]);
      expect(hits, isNotEmpty);
    }
  });

  test('names questions exclude disputed/reserved names', () {
    final eng = QuizEngine(data, names, seed: 1);
    final bad = names.where((n) => n.state.isNotEmpty).map((n) => n.name).toSet();
    for (var i = 0; i < 100; i++) {
      final q = eng.one(LearnTopic.names);
      for (final b in bad) {
        expect(q.prompt.contains('«$b»'), isFalse);
      }
    }
  });

  test('store: best score, totals and streak across days', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final p = await SharedPreferences.getInstance();
    var now = DateTime(2026, 12, 10);
    final s = LearnStore(p, now: () => now);
    await s.record('quran', 7, 10);
    await s.record('quran', 5, 10);
    expect(s.best('quran'), 70);
    expect(s.answered, 20);
    expect(s.correct, 12);
    expect(s.streak, 1);
    now = DateTime(2026, 12, 11);
    await s.record('names', 10, 10);
    expect(s.streak, 2);
    now = DateTime(2026, 12, 14);
    await s.record('names', 1, 10);
    expect(s.streak, 1);
  });

  testWidgets('play a full quiz, see explanations, result, stats update; flashcards flip', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: LearnPage(prefs: prefs, config: RemoteConfig.defaults(), seed: 5, loader: () async => NamesBundle(names, data, Tafsir.parse(File('../../packages/quran/assets/data/tafsir-muyassar.json').readAsStringSync()))))));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('learn-stats')), findsOneWidget);
    await t.tap(find.byKey(const Key('topic-quran')));
    await t.pumpAndSettle();
    for (var i = 0; i < 10; i++) {
      expect(find.byKey(const Key('quiz-progress')), findsOneWidget);
      await t.tap(find.byKey(const Key('opt-0')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('quiz-explain')), findsOneWidget);
      await t.tap(find.byKey(const Key('quiz-next')));
      await t.pumpAndSettle();
    }
    expect(find.byKey(const Key('quiz-score')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('quiz-close')), 400);
    await t.tap(find.byKey(const Key('quiz-close')));
    await t.pumpAndSettle();
    expect(prefs.getInt('learn.answered'), 10);
    expect(prefs.getInt('learn.streak'), 1);
  });

  testWidgets('flashcards flip and move', (t) async {
    await t.pumpWidget(MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: FlashcardsPage(names: names.where((n) => n.state.isEmpty && n.meaning.isNotEmpty).toList()))));
    final front = (t.widget(find.byKey(const Key('flash-text'))) as Text).data;
    await t.tap(find.byKey(const Key('flash-card')));
    await t.pumpAndSettle();
    expect((t.widget(find.byKey(const Key('flash-text'))) as Text).data, isNot(front));
    await t.tap(find.byKey(const Key('flash-next')));
    await t.pumpAndSettle();
    expect(find.text('2 / ${names.where((n) => n.state.isEmpty && n.meaning.isNotEmpty).length}'), findsOneWidget);
  });

  test('levels restrict the question types and the daily challenge is deterministic per day', () {
    final easy = QuizEngine(data, names, seed: 3).build(LearnTopic.quran, 60, level: LearnLevel.easy);
    expect(easy.every((q) => !q.prompt.startsWith('في أي سورة') && !q.prompt.startsWith('يبدأ الجزء')), isTrue);
    final hard = QuizEngine(data, names, seed: 3).build(LearnTopic.quran, 40, level: LearnLevel.hard);
    expect(hard.every((q) => q.prompt.startsWith('في أي سورة') || q.prompt.startsWith('يبدأ الجزء')), isTrue);
    final a = QuizEngine(data, names, seed: 20261215).build(LearnTopic.mixed, 10).map((q) => q.prompt).toList();
    final b = QuizEngine(data, names, seed: 20261215).build(LearnTopic.mixed, 10).map((q) => q.prompt).toList();
    expect(a, b);
  });

  test('XP, level and the once-a-day challenge', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    var day = DateTime(2026, 12, 15);
    final s = LearnStore(prefs, now: () => day);
    expect(s.level, 1);
    await s.record('mixed', 8, 10);
    expect(s.xp, 80);
    await s.recordDaily(7);
    expect(s.dailyDone, isTrue);
    expect(s.xp, 130);
    await s.recordDaily(10); // second attempt the same day is ignored
    expect(s.dailyScore, 7);
    expect(s.xp, 130);
    for (var i = 0; i < 4; i++) {
      await s.record('mixed', 10, 10);
    }
    expect(s.level, 2);
    day = DateTime(2026, 12, 16);
    expect(s.dailyDone, isFalse);
    expect(s.dailiesCompleted, 1);
  });
}
