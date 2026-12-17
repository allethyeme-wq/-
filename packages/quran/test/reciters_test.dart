import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

void main() {
  licensedTests();
  test('Alafasy/Sudais have every ayah and correct everyayah URLs', () {
    expect(alafasy.ayahUrl(1, 1), 'https://everyayah.com/data/Alafasy_128kbps/001001.mp3');
    expect(sudais.ayahUrl(114, 6),
        'https://everyayah.com/data/Abdurrahmaan_As-Sudais_192kbps/114006.mp3');
    expect(alafasy.hasAyah(2, 286), isTrue);
  });

  test('Masad: only the available recordings, option hidden elsewhere', () {
    expect(masad.hasAyah(2, 255), isTrue);
    expect(masad.hasAyah(1, 1), isFalse);
    expect(masad.hasAyah(19, 60), isFalse);
    expect(masad.hasAyah(19, 61), isTrue);
    expect(masad.hasAyah(19, 98), isTrue);
    expect(masad.hasAyah(19, 99), isFalse);
    expect(masad.hasAyah(16, 70), isFalse);
    expect(masad.hasAyah(16, 98), isTrue);
    expect(masad.hasSura(88, 26), isTrue);
    expect(masad.hasSura(19, 98), isFalse);
    expect(recitersFor(1, 1).map((r) => r.id), ['alafasy', 'sudais']);
    expect(recitersFor(88, 1).map((r) => r.id), ['alafasy', 'sudais', 'masad']);
  });

  test('each reciter maps to its remote feature flag', () {
    expect(allReciters.map((r) => r.featureId), ['reciterAlafasy', 'reciterSudais', 'reciterMasad']);
  });

  test('Masad can be disabled remotely', () {
    expect(recitersFor(88, 1, disabledIds: {'masad'}).map((r) => r.id), ['alafasy', 'sudais']);
  });

  test('Masad uses stable public download links only, 13 mapped clips', () {
    expect(masad.clips.length, 13);
    for (final c in masad.clips) {
      expect(c.url, startsWith('https://www.nourelquran.com/force_download.php?id='));
      expect(c.url, isNot(contains('token')));
      expect(c.url, isNot(contains('expires')));
    }
  });
}

void licensedTests() {
  group('licensed reciters', () {
    Map<String, Object?> ok() => {
          'reciters': [
            {
              'id': 'x', 'nameAr': 'قارئ', 'urlTemplate': 'https://h.example/a/{sss}{aaa}.mp3',
              'licenseName': 'CC BY 4.0', 'permissionUrl': 'https://h.example/license', 'enabled': true,
            }
          ]
        };
    test('complete entry accepted with correct URL', () {
      final r = parseLicensedReciters(ok()).single;
      expect(r.ayahUrl(2, 5), 'https://h.example/a/002005.mp3');
      expect(r.licenseLine, 'قارئ — CC BY 4.0');
      expect(r.hasAyah(114, 6), isTrue);
    });
    test('incomplete / disabled / insecure entries are ignored', () {
      for (final k in ['licenseName', 'permissionUrl', 'nameAr', 'urlTemplate']) {
        final m = ok();
        ((m['reciters']! as List).first as Map).remove(k);
        expect(parseLicensedReciters(m), isEmpty, reason: k);
      }
      final d = ok();
      ((d['reciters']! as List).first as Map)['enabled'] = false;
      expect(parseLicensedReciters(d), isEmpty);
      final h = ok();
      ((h['reciters']! as List).first as Map)['urlTemplate'] = 'http://h/{sss}{aaa}.mp3';
      expect(parseLicensedReciters(h), isEmpty);
      expect(parseLicensedReciters(null), isEmpty);
      expect(parseLicensedReciters({'reciters': []}), isEmpty);
    });
  });
}
