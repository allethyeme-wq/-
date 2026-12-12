import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

QuranData load() => QuranData.parse(
      File('assets/data/quran-uthmani.txt').readAsStringSync(),
      File('assets/data/quran-data.xml').readAsStringSync(),
    );

void main() {
  final q = load();

  test('6236 ayat, 114 suras, 604 pages, 30 juz, 240 quarters', () {
    expect(q.ayat.length, 6236);
    expect(q.suras.length, 114);
    expect(q.pageStarts.length, 604);
    expect(q.juz.length, 30);
    expect(q.hizbQuarters.length, 240);
    expect(q.sajdas.length, 15);
  });

  test('ayah order: suras ascending, ayat 1..n contiguous, counts match metadata', () {
    var i = 0;
    for (final s in q.suras) {
      for (var a = 1; a <= s.ayas; a++) {
        final x = q.ayat[i++];
        expect([x.sura, x.aya], [s.index, a]);
      }
    }
    expect(i, 6236);
  });

  test('page layout: page 1 = 1:1, starts strictly increase, pages tile all ayat', () {
    expect(q.pageStarts.first.sura, 1);
    var total = 0;
    var prev = -1;
    for (var p = 1; p <= 604; p++) {
      final list = q.ayatOfPage(p);
      expect(list, isNotEmpty, reason: 'page $p');
      final pos = q.positionOf(list.first.sura, list.first.aya);
      expect(pos, greaterThan(prev));
      prev = pos;
      total += list.length;
      for (final a in list) {
        expect(q.pageOf(a.sura, a.aya), p);
      }
    }
    expect(total, 6236);
  });

  test('known landmarks (Madinah mushaf)', () {
    expect(q.pageOf(1, 1), 1);
    expect(q.pageOf(2, 1), 2);
    expect(q.pageOf(114, 6), 604);
    expect(q.juzOf(1, 1), 1);
    expect(q.juzOf(2, 142), 2);
    expect(q.juzOf(78, 1), 30);
    expect(q.juzOf(114, 6), 30);
    expect(q.hizbOf(1, 1), 1);
    expect(q.hizbOf(114, 6), 60);
    expect(q.pageOfJuz(30), q.pageOf(78, 1));
  });

  test('text is unmodified Tanzil (first ayah and sha-visible sample)', () {
    // Never hand-typed Quran text: compare with the raw file line itself.
    final raw = File('assets/data/quran-uthmani.txt')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('1|1|'));
    expect(q.ayah(1, 1)!.text, raw.substring(4));
    expect(q.ayah(1, 8), isNull);
    expect(q.ayatOfSura(2).length, 286);
  });

  test('search is diacritics-insensitive', () {
    final r = q.search('الحمد لله رب', limit: 5);
    expect(r.first.sura, 1);
    expect(r.first.aya, 2);
  });

  test('Tafsir: 6236 entries match the text ayat, with attribution', () {
    final t = Tafsir.parse(File('assets/data/tafsir-muyassar.json').readAsStringSync());
    expect(t.count, 6236);
    for (final a in q.ayat) {
      final e = t.of(a.sura, a.aya);
      expect(e, isNotNull, reason: '${a.sura}:${a.aya}');
      expect(e!.text.trim(), isNotEmpty);
    }
    expect(t.meta.attribution, contains('التفسير الميسر'));
    expect(t.meta.attribution, contains('QuranEnc.com'));
  });

  test('every font-relevant character is present in the KFGQPC cmap (checked in CI by verify script)', () {
    expect(File('assets/data/UthmanicHafs.ttf').existsSync(), isTrue);
    expect(File('assets/data/FONT_LICENSE.txt').readAsStringSync(), contains('KFGQPC'));
  });
}
