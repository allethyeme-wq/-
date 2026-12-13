import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
  test('only verified items are parsed; the shipped data file has none until review is complete', () {
    final c = parseAdhkar(_fixture);
    expect(c.single.items.map((e) => e.id), <String>['a']);
    final shipped = parseAdhkar(File('assets/data/adhkar.json').readAsStringSync());
    expect(shipped, isEmpty);
    expect(jsonDecode(File('assets/data/adhkar.json').readAsStringSync())['chapters'], isEmpty);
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
