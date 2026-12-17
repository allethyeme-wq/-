/// Reciter catalog. Alafasy and Sudais use everyayah.com per-ayah files;
/// Masad (exception) uses only the recordings published on nourelquran.com.
/// No temporary/signed links are used anywhere.
enum ReciterSource { everyayah, nourelquran, licensed }

class AudioClip {
  const AudioClip({required this.url, required this.sura, required this.fromAya, required this.toAya, this.label});
  final String url;
  final int sura;
  final int fromAya;
  final int toAya;
  final String? label;

  bool covers(int s, int a) => s == sura && a >= fromAya && a <= toAya;
}

class Reciter {
  const Reciter({
    required this.id,
    required this.nameAr,
    required this.source,
    required this.featureId,
    this.everyAyahFolder,
    this.clips = const [],
    this.partialCoverage = false,
    this.urlTemplate,
    this.licenseLine,
  });

  final String id;
  final String nameAr;
  final ReciterSource source;

  /// Remote-config feature flag that enables/disables this reciter (admin dashboard).
  final String featureId;
  final String? everyAyahFolder;
  final List<AudioClip> clips;

  /// For [ReciterSource.licensed]: https URL with {sss} and {aaa} placeholders.
  final String? urlTemplate;

  /// Credit/licence line shown with the reciter (required for licensed reciters).
  final String? licenseLine;

  /// True when only some ayat are available (Masad).
  final bool partialCoverage;

  /// Whether this reciter has audio for the ayah. Full-coverage reciters: always.
  bool hasAyah(int sura, int aya) {
    if (!partialCoverage) return true;
    return clips.any((c) => c.covers(sura, aya));
  }

  /// Whole-surah availability (every ayah covered). [ayahCount] from QuranData.
  bool hasSura(int sura, int ayahCount) {
    if (!partialCoverage) return true;
    for (var a = 1; a <= ayahCount; a++) {
      if (!hasAyah(sura, a)) return false;
    }
    return true;
  }

  /// Audio URL for one ayah (everyayah files are SSSAAA.mp3).
  String? ayahUrl(int sura, int aya) {
    if (source == ReciterSource.everyayah) {
      final s = sura.toString().padLeft(3, '0');
      final a = aya.toString().padLeft(3, '0');
      return 'https://everyayah.com/data/$everyAyahFolder/$s$a.mp3';
    }
    if (source == ReciterSource.licensed) {
      return urlTemplate!
          .replaceAll('{sss}', sura.toString().padLeft(3, '0'))
          .replaceAll('{aaa}', aya.toString().padLeft(3, '0'));
    }
    return clipFor(sura, aya)?.url;
  }

  /// The first clip containing the ayah (Masad). A clip plays from its own
  /// start: no per-ayah timestamps are published, so none are invented.
  AudioClip? clipFor(int sura, int aya) {
    for (final c in clips) {
      if (c.covers(sura, aya)) return c;
    }
    return null;
  }
}

const String _nq = 'https://www.nourelquran.com/force_download.php?id=';

const Reciter alafasy = Reciter(
  id: 'alafasy',
  featureId: 'reciterAlafasy',
  nameAr: 'مشاري راشد العفاسي',
  source: ReciterSource.everyayah,
  everyAyahFolder: 'Alafasy_128kbps',
);

const Reciter sudais = Reciter(
  id: 'sudais',
  featureId: 'reciterSudais',
  nameAr: 'عبدالرحمن السديس',
  source: ReciterSource.everyayah,
  everyAyahFolder: 'Abdurrahmaan_As-Sudais_192kbps',
);

/// Source page: https://www.nourelquran.com/swars-143.html (14 recordings).
/// Track 7321 is an unmapped compilation (no ayah mapping) so it is not listed.
const Reciter masad = Reciter(
  id: 'masad',
  featureId: 'reciterMasad',
  nameAr: 'عبدالرحمن مسعد',
  source: ReciterSource.nourelquran,
  partialCoverage: true,
  clips: [
    AudioClip(url: '${_nq}7320', sura: 2, fromAya: 1, toAya: 286),
    AudioClip(url: '${_nq}7322', sura: 100, fromAya: 1, toAya: 11),
    AudioClip(url: '${_nq}7323', sura: 87, fromAya: 1, toAya: 19),
    AudioClip(url: '${_nq}7324', sura: 32, fromAya: 1, toAya: 30),
    AudioClip(url: '${_nq}7325', sura: 73, fromAya: 1, toAya: 20),
    AudioClip(url: '${_nq}7334', sura: 19, fromAya: 61, toAya: 68),
    AudioClip(url: '${_nq}7335', sura: 19, fromAya: 65, toAya: 98),
    AudioClip(url: '${_nq}7336', sura: 107, fromAya: 1, toAya: 7),
    AudioClip(url: '${_nq}7337', sura: 88, fromAya: 1, toAya: 26),
    AudioClip(url: '${_nq}7338', sura: 24, fromAya: 36, toAya: 38),
    AudioClip(url: '${_nq}7339', sura: 16, fromAya: 52, toAya: 64),
    AudioClip(url: '${_nq}7340', sura: 16, fromAya: 97, toAya: 99),
    AudioClip(url: '${_nq}7341', sura: 23, fromAya: 51, toAya: 92),
  ],
);

/// Reciters selectable for an ayah. [disabledIds] comes from remote config
/// (admin dashboard); a disabled reciter never appears.
List<Reciter> recitersFor(int sura, int aya, {Set<String> disabledIds = const {}}) {
  return [alafasy, sudais, masad]
      .where((r) => !disabledIds.contains(r.id) && r.hasAyah(sura, aya))
      .toList(growable: false);
}

const List<Reciter> allReciters = [alafasy, sudais, masad];

/// Reciters whose rights holder (or a clear public licence) allows use in the
/// app. Entries live in `assets/data/licensed_reciters.json`; the list ships
/// EMPTY. An entry is accepted only when ALL of these hold: enabled == true,
/// a name, an https urlTemplate with {sss} and {aaa}, a licenseName and a
/// proof (permissionUrl or permissionNote). Anything else is ignored, so a
/// half-filled entry can never reach users.
List<Reciter> parseLicensedReciters(Object? json) {
  final out = <Reciter>[];
  if (json is! Map || json['reciters'] is! List) return out;
  for (final e in json['reciters'] as List) {
    if (e is! Map) continue;
    String? str(String k) {
      final v = e[k];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    final id = str('id'), name = str('nameAr'), tpl = str('urlTemplate'), lic = str('licenseName');
    final proof = str('permissionUrl') ?? str('permissionNote');
    if (e['enabled'] != true || id == null || name == null || tpl == null || lic == null || proof == null) continue;
    if (!tpl.startsWith('https://') || !tpl.contains('{sss}') || !tpl.contains('{aaa}')) continue;
    out.add(Reciter(
      id: id,
      nameAr: name,
      source: ReciterSource.licensed,
      featureId: 'licensed:$id',
      urlTemplate: tpl,
      licenseLine: '$name — $lic',
    ));
  }
  return out;
}
