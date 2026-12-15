import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/hifz/hifz_page.dart';
import 'package:mishkat_app/hifz/hifz_store.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

QuranData _data() => QuranData.parse(
    File('../../packages/quran/assets/data/quran-uthmani.txt').readAsStringSync(), File('../../packages/quran/assets/data/quran-data.xml').readAsStringSync());

void main() {
  final data = _data();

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
    expect(find.byKey(const ValueKey('hifz-start')), findsOneWidget);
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
