import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:mishkat_app/adhkar/adhkar_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

// Placeholder strings only: no religious text is typed in tests.
const _fixture = '''
{"chapters":[{"id":"c1","title":"فصل تجريبي","items":[
 {"id":"a","text":"نص تجريبي أ","count":3,"source":"مصدر تجريبي","takhrij":"تخريج تجريبي","grade":"درجة تجريبية","verified":true},
 {"id":"b","text":"نص غير موثق","count":1,"source":"x","verified":false}]}]}
''';

void main() {
  adminControlTests();
  searchTests();
  test('verified items always parse; auto-matched only on request; pending never', () {
    final c = parseAdhkar(_fixture);
    expect(c.single.items.map((e) => e.id), <String>['a']);
    final withAuto = parseAdhkar(
        '{"chapters":[{"id":"c","title":"t","items":['
        '{"id":"v","text":"x","count":1,"source":"s","status":"verified"},'
        '{"id":"u","text":"y","count":2,"source":"s","status":"auto"},'
        '{"id":"n","text":"z","count":1,"source":"","status":"auto"},'
        '{"id":"p","text":"w","count":1,"source":"s","status":"pending"}]}]}',
        includeAuto: true);
    expect(withAuto.single.items.map((e) => e.id), <String>['v', 'u']);
    expect(withAuto.single.items.last.autoMatched, isTrue);
    expect(withAuto.single.items.first.autoMatched, isFalse);
  });

  test('shipped adhkar.json: nothing pending is ever exposed; auto items all carry a source and a count', () {
    final raw = File('assets/data/adhkar.json').readAsStringSync();
    expect(parseAdhkar(raw).expand((c) => c.items).every((d) => d.verified), isTrue);
    final all = parseAdhkar(raw, includeAuto: true).expand((c) => c.items).toList();
    expect(all.length, greaterThanOrEqualTo(15));
    for (final d in all) {
      expect(d.source, isNotEmpty);
      expect(d.count, greaterThan(0));
    }
    final ids = (jsonDecode(raw)['chapters'] as List).expand((c) => c['items'] as List).where((i) => i['status'] == 'pending').map((i) => i['id']).toSet();
    expect(all.any((d) => ids.contains(d.id)), isFalse);
  });

  testWidgets('empty data shows the pending message and no text', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl, child: AdhkarPage(prefs: prefs, loader: () async => <AdhkarChapter>[]))));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('adhkar-pending')), findsOneWidget);
  });

  testWidgets('counter stops at target, resets, favorites persist, progress is per day', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    var day = DateTime(2026, 12, 13);
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: AdhkarPage(prefs: prefs, loader: () async => parseAdhkar(_fixture), now: () => day))));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('chapter-c1')));
    await t.pumpAndSettle();
    expect(find.text('نص تجريبي أ'), findsOneWidget);
    expect(find.text('نص غير موثق'), findsNothing);
    await t.tap(find.byKey(const ValueKey('src-toggle-a')));
    await t.pumpAndSettle();
    expect(find.textContaining('تخريج تجريبي'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await t.tap(find.byKey(const ValueKey('tap-a')));
      await t.pump();
    }
    expect(find.text('3 / 3'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('favd-a')));
    await t.pump();
    expect(AdhkarStore(prefs).favorites, <String>{'a'});
    final st = AdhkarStore(prefs, now: () => day);
    expect(st.progress('a'), 3);
    day = DateTime(2026, 12, 14);
    expect(AdhkarStore(prefs, now: () => day).progress('a'), 0);
    await t.tap(find.byKey(const ValueKey('reset-a')));
    await t.pump();
    expect(find.text('0 / 3'), findsOneWidget);
  });
}

void adminControlTests() {
  testWidgets('admin config controls the favourite/share buttons and the reviewer badge shows', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final shared = <String>[];
    final json = '{"chapters":[{"id":"c","title":"باب","items":[{"id":"x1","text":"نص","count":1,"source":"مصدر","status":"verified","reviewedBy":"أ. فلان"}]}]}';
    Future<void> boot(RemoteConfig cfg) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl,
              child: AdhkarPage(prefs: prefs, loader: () async => parseAdhkar(json), config: cfg, shareText: (s) async => shared.add(s)))));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('chapter-c')));
      await t.pumpAndSettle();
    }

    await boot(RemoteConfig.defaults());
    expect(find.byKey(const ValueKey('reviewed-x1')), findsOneWidget);
    expect(find.byKey(const ValueKey('favd-x1')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('share-x1')));
    expect(shared.single, contains('نص'));
    expect(shared.single, contains('المصدر: مصدر'));
    await boot(RemoteConfig.defaults().withButton('adhkar.favorite', false).withButton('adhkar.share', false));
    expect(find.byKey(const ValueKey('favd-x1')), findsNothing);
    expect(find.byKey(const ValueKey('share-x1')), findsNothing);
    expect(find.byKey(const ValueKey('copy-x1')), findsOneWidget);
  });
}

void searchTests() {
  testWidgets('many chapters: search filters by title', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final chapters = <AdhkarChapter>[
      for (var i = 0; i < 8; i++)
        AdhkarChapter('c$i', i == 3 ? 'دعاء السفر' : 'باب $i', const <Dhikr>[Dhikr(id: 'x', text: 't', count: 1, source: 's', verified: true)]),
    ];
    await t.pumpWidget(MaterialApp(
        home: Directionality(textDirection: TextDirection.rtl, child: AdhkarPage(prefs: prefs, loader: () async => chapters))));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('adhkar-search')), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('adhkar-search')), 'السفر');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('chapter-c3')), findsOneWidget);
    expect(find.byKey(const ValueKey('chapter-c1')), findsNothing);
    await t.enterText(find.byKey(const ValueKey('adhkar-search')), 'zzz');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('adhkar-no-match')), findsOneWidget);
  });
}
