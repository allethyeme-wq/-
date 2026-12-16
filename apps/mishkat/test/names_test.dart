import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/names/names_page.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

NamesBundle _bundle() {
  final names = parseNames(File('assets/data/names_99.json').readAsStringSync());
  const dir = '../../packages/quran/assets/data/';
  final data = QuranData.parse(
      File('${dir}quran-uthmani.txt').readAsStringSync(), File('${dir}quran-data.xml').readAsStringSync());
  final tafsir = Tafsir.parse(File('${dir}tafsir-muyassar.json').readAsStringSync());
  return NamesBundle(names, data, tafsir);
}

String _skel(String s) => QuranData.normalize(s).replaceAll('ا', '').replaceAll('ؤ', 'ء').replaceAll('ئ', 'ء');

void main() {
  test('exactly 99 unique names, each with a meaning and documented evidence', () {
    final b = _bundle();
    expect(b.names.length, 99);
    expect(b.names.map((n) => n.name).toSet().length, 99);
    for (final n in b.names) {
      expect(n.meaning.trim(), isNotEmpty, reason: n.name);
      if (n.fromQuran) {
        final v = b.data.ayah(n.sura!, n.aya!);
        expect(v, isNotNull, reason: '${n.name} ${n.sura}:${n.aya}');
        expect(b.tafsir.of(n.sura!, n.aya!), isNotNull, reason: 'no tafsir ${n.name}');
      } else {
        expect(n.evidence.trim(), isNotEmpty, reason: n.name);
        expect(n.grade.trim(), isNotEmpty, reason: n.name);
      }
    }
  });

  test('undisputed Quran names literally occur in their cited verse; disputed/reserved carry a note', () {
    final b = _bundle();
    for (final n in b.names) {
      if (n.state.isNotEmpty) {
        expect(n.note.trim(), isNotEmpty, reason: '${n.name} needs a scholarly note');
        continue;
      }
      if (!n.fromQuran) continue;
      var bare = _skel(n.name);
      if (n.name.startsWith('ال')) bare = bare.substring(1);
      expect(_skel(b.data.ayah(n.sura!, n.aya!)!.text).contains(bare), isTrue, reason: '${n.name} not in ${n.sura}:${n.aya}');
    }
  });

  test('excluded names are absent; the list never claims to be exhaustive', () {
    final names = _bundle().names.map((n) => n.name).toSet();
    expect(names.contains('الجواد'), isFalse);
    expect(names.contains('المحسن'), isFalse);
    expect(names.containsAll(<String>['الله', 'الوتر', 'الحفي', 'الرب']), isTrue);
    expect(kNamesDisclaimer, contains('وليست حصراً لجميع أسماء الله'));
    expect(kNamesDisclaimer, contains('اجتهاد'));
  });

  testWidgets('list, search, favorites, Quran detail and Sunnah detail', (t) async {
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
    expect(find.byKey(const ValueKey('name-meaning')), findsOneWidget);
    final detailScroll = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).last;
    await t.scrollUntilVisible(find.byKey(const ValueKey('name-verse')), 300, scrollable: detailScroll);
    expect(find.text(b.data.ayah(1, 3)!.text), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const ValueKey('name-tafsir')), 300, scrollable: detailScroll);
    expect(find.byKey(const ValueKey('name-tafsir')), findsOneWidget);
    // swipe/step to the neighbouring name
    await t.scrollUntilVisible(find.byKey(const ValueKey('name-position')), -600, scrollable: detailScroll);
    expect(find.byKey(const ValueKey('name-position')), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('names-search')), 'الوتر');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('name-الوتر')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const ValueKey('name-grade')), 300,
        scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).last);
    expect(find.byKey(const ValueKey('name-grade')), findsOneWidget);
    expect(find.textContaining('مسلم ٢٦٧٧'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('names-search')), 'الحفي');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('name-الحفي')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('name-note')), findsOneWidget);
    expect(find.textContaining('تردّد الشيخ'), findsOneWidget);
  });
}
