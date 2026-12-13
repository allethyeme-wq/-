import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/poetry/poetry_page.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final poems = parsePoems(File('assets/data/poems.json').readAsStringSync());

  test('poems have source, licence and well-formed verses', () {
    expect(poems.length, greaterThanOrEqualTo(6));
    for (final p in poems) {
      expect(p.source, startsWith('https://ar.wikisource.org/'));
      expect(p.license, contains('CC BY-SA'));
      expect(p.verses.length, greaterThan(8));
      for (final v in p.verses) {
        expect(v.length, 2);
        expect(v[0], isNotEmpty);
        expect(v[1], isNotEmpty);
        expect(v.join(), isNot(contains('{{')));
        expect(v.join(), isNot(contains('ـ')));
      }
    }
  });

  testWidgets('open poem, favorite, copy, share; buttons hidden by dashboard', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    String? shared;
    String? clip;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') clip = (c.arguments as Map)['text'] as String;
      return null;
    });
    Widget app(RemoteConfig cfg) => MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: PoetryPage(prefs: prefs, config: cfg, loader: () async => poems, share: (s) async => shared = s)));
    await t.pumpWidget(app(RemoteConfig.defaults()));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('poetry-note')), findsOneWidget);
    await t.tap(find.byKey(Key('poem-${poems.first.id}')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('poem-fav')));
    await t.tap(find.byKey(const Key('poem-copy')));
    await t.tap(find.byKey(const Key('poem-share')));
    await t.pump();
    expect(prefs.getStringList('poetry.fav'), <String>[poems.first.id]);
    expect(clip, poems.first.plain);
    expect(shared, poems.first.plain);
    await t.scrollUntilVisible(find.byKey(const Key('poem-source')), 500, scrollable: find.byType(Scrollable).last);
    expect(find.byKey(const Key('poem-source')), findsOneWidget);

    final hidden = RemoteConfig.defaults().withButton('poetry.copy', false).withButton('poetry.share', false);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(hidden));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key('poem-${poems.first.id}')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('poem-copy')), findsNothing);
    expect(find.byKey(const Key('poem-share')), findsNothing);
  });
}
