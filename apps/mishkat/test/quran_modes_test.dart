import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/quran/quran_modes.dart';

import 'quran_test.dart' show makeStore;

void main() {
  test('sura question: correct option is the real sura of the real (unmodified) ayah text', () async {
    final store = await makeStore();
    for (var seed = 0; seed < 300; seed++) {
      final q = buildSuraQuestion(store.data, seed);
      expect(q.text, store.data.ayah(q.sura, q.aya)!.text);
      expect(q.options[q.correctIndex], store.data.sura(q.sura).name);
      expect(q.options.toSet().length, 4);
    }
    expect(buildSuraQuestion(store.data, 5).text, buildSuraQuestion(store.data, 5).text);
  });

  test('flashcard deck prefers the reader\'s own favourites, else a varied set', () async {
    final empty = await makeStore();
    expect(flashcardDeck(empty).length, 10);
    final mine = await makeStore({'quran.favorites': <String>['2255']});
    final deck = flashcardDeck(mine);
    expect(deck.map((e) => e.key), contains(2255));
  });

  testWidgets('quiz flow: answer, feedback, finish with a score, restart', (t) async {
    t.view.physicalSize = const Size(800, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final store = await makeStore();
    await t.pumpWidget(MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: SuraQuizPage(store: store, count: 2))));
    for (var i = 0; i < 2; i++) {
      final q = buildSuraQuestion(store.data, 7 + i * 31);
      await t.tap(find.byKey(ValueKey('opt-${q.correctIndex}')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('quiz-feedback')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('quiz-next')));
      await t.pumpAndSettle();
    }
    expect(t.widget<Text>(find.byKey(const ValueKey('quiz-score'))).data, '2 / 2');
    await t.tap(find.byKey(const ValueKey('quiz-again')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('quiz-ayah')), findsOneWidget);
  });

  testWidgets('flashcards: tap flips to sura+ayah, next advances', (t) async {
    final store = await makeStore();
    await t.pumpWidget(MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: FlashcardsPage(store: store))));
    expect(find.byKey(const ValueKey('flash-text')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('flash-card')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('flash-answer')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('flash-next')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('flash-text')), findsOneWidget);
    expect(find.text('البطاقة 2 من 10'), findsOneWidget);
  });
}
