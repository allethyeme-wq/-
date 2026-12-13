import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/names/names_page.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

NamesBundle _bundle() {
  final raw = jsonDecode(File('assets/data/names_quran.json').readAsStringSync()) as Map<String, dynamic>;
  final names = <QuranName>[
    for (final e in raw['names'] as List) QuranName('${(e as Map)['name']}', e['sura'] as int, e['aya'] as int),
  ];
  const dir = '../../packages/quran/assets/data/';
  final data = QuranData.parse(
      File('${dir}quran-uthmani.txt').readAsStringSync(), File('${dir}quran-data.xml').readAsStringSync());
  final tafsir = Tafsir.parse(File('${dir}tafsir-muyassar.json').readAsStringSync());
  return NamesBundle(names, data, tafsir);
}

String _skel(String s) => QuranData.normalize(s).replaceAll('ا', '').replaceAll('ؤ', 'ء').replaceAll('ئ', 'ء');

void main() {
  test('every name is documented by a real verse that contains it, with a tafsir', () {
    final b = _bundle();
    expect(b.names.length, greaterThan(60));
    final seen = <String>{};
    for (final n in b.names) {
      expect(seen.add(n.name), isTrue, reason: 'duplicate ${n.name}');
      final v = b.data.ayah(n.sura, n.aya);
      expect(v, isNotNull, reason: '${n.name} ${n.sura}:${n.aya}');
      var bare = _skel(n.name);
      if (n.name.startsWith('ال') || n.name.startsWith('ٱل')) bare = bare.substring(1);
      expect(_skel(v!.text).contains(bare), isTrue, reason: '${n.name} not in ${n.sura}:${n.aya}');
      expect(b.tafsir.of(n.sura, n.aya), isNotNull, reason: 'no tafsir for ${n.sura}:${n.aya}');
    }
  });

  test('no claim of the 99 names list in the disclaimer; it denies it', () {
    expect(kNamesDisclaimer, contains('ليست قائمة الأسماء التسعة والتسعين'));
    expect(kNamesDisclaimer, contains('ولا مصدراً لحصر الأسماء'));
  });

  testWidgets('list, search, favorites persist, detail shows verse + tafsir + reference', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final b = _bundle();
    await t.pumpWidget(MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: NamesPage(prefs: prefs, loader: () async => b)),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('names-disclaimer')), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('names-search')), 'الرحمن');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('name-الرحمن')), findsOneWidget);
    expect(find.byKey(const ValueKey('name-الملك')), findsNothing);
    await t.tap(find.byKey(const ValueKey('fav-الرحمن')));
    await t.pumpAndSettle();
    expect(prefs.getStringList('names.fav'), <String>['الرحمن']);
    await t.tap(find.byKey(const ValueKey('name-الرحمن')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('name-ref')), findsOneWidget);
    final v = b.data.ayah(1, 3)!.text;
    expect(find.text(v), findsOneWidget);
    expect(find.byKey(const ValueKey('name-tafsir')), findsOneWidget);
  });
}
