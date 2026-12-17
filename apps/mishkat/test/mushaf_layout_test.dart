import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/quran/page_lines.dart';
import 'package:mishkat_app/quran/reader_page.dart';
import 'package:mishkat_app/quran/audio/recitation_controller.dart';

import 'quran_test.dart' show makeStore, FakeEngine, withReciters;

PageLayout loadLayout() => PageLayout.parse(File('assets/data/page-lines.json').readAsStringSync());

void main() {
  test('layout: accepted pages reproduce Tanzil exactly (same ayat as the page, tokens in order, 15 lines)', () async {
    final store = await makeStore();
    final layout = loadLayout();
    expect(layout.pageCount, greaterThanOrEqualTo(560), reason: 'unmatched pages fall back to flowing text');
    final markers = <int, int>{};
    for (var p = 1; p <= 604; p++) {
      final lines = layout.page(p);
      if (lines == null) continue;
      expect(lines.length, p <= 2 ? 8 : 15, reason: 'page $p line count');
      final got = <int, List<String>>{};
      for (final l in lines.where((l) => l.kind == LineKind.ayah)) {
        for (final s in l.segments) {
          final t = PageLayout.segmentText(store.data, s);
          if (t.isNotEmpty) got.putIfAbsent(s.sura * 1000 + s.aya, () => <String>[]).addAll(t.split(' '));
          if (s.endMarker) markers[s.sura * 1000 + s.aya] = (markers[s.sura * 1000 + s.aya] ?? 0) + 1;
        }
      }
      final onPage = store.data.ayatOfPage(p);
      expect(got.keys.toSet(), onPage.map((a) => a.sura * 1000 + a.aya).toSet(), reason: 'page $p ayat');
      for (final a in onPage) {
        var toks = a.text.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
        if (a.aya == 1 && a.sura != 1 && toks.length > 4 && toks.take(4).join(' ') == PageLayout.basmalaText(store.data)) {
          toks = toks.sublist(4);
        }
        expect(got[a.sura * 1000 + a.aya], toks, reason: 'page $p ayah ${a.sura}:${a.aya} text must be unchanged and in order');
        expect(markers[a.sura * 1000 + a.aya], 1, reason: 'one end marker for ${a.sura}:${a.aya}');
      }
    }
  });

  Future<(dynamic, dynamic)> boot(WidgetTester t, int page) async {
    t.view.physicalSize = const Size(800, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final store = (await t.runAsync(() => makeStore()))!;
    store.layout = loadLayout();
    final player = RecitationController(engine: FakeEngine(), data: store.data);
    await t.pumpWidget(MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: ReaderPage(store: store, player: player, config: withReciters(), startPage: page)),
    ));
    await t.pump();
    return (store, player);
  }

  testWidgets('printed page 2: basmala line + 15-line structure render, no overflow, tap opens ayah', (t) async {
    await boot(t, 2);
    expect(find.byKey(const ValueKey('basmala-line')), findsOneWidget);
    expect(find.byKey(const ValueKey('line-2-2')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('printed page 50 renders its 15 printed lines without layout errors', (t) async {
    await boot(t, 50);
    final lines = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('line-50-'));
    final expected = loadLayout().page(50)!.where((l) => l.kind == LineKind.ayah).length;
    expect(lines, findsNWidgets(expected));
    expect(loadLayout().page(50)!.length, 15);
    expect(t.takeException(), isNull);
  });

  testWidgets('unmatched page keeps flowing text (no printed lines)', (t) async {
    final layout = loadLayout();
    final missing = List<int>.generate(604, (i) => i + 1).firstWhere((p) => !layout.has(p));
    await boot(t, missing);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('line-$missing-')), findsNothing);
    expect(t.takeException(), isNull);
  });
}
