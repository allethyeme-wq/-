import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

void main() {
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
