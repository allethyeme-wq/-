import 'dart:convert';

/// Tafsir text exactly as published by the source (never modified).
class TafsirEntry {
  const TafsirEntry(this.sura, this.aya, this.arabicText, this.text);
  final int sura;
  final int aya;
  final String arabicText;
  final String text;
}

class TafsirMeta {
  const TafsirMeta({
    required this.title,
    required this.distributor,
    required this.sourceUrl,
    required this.retrievedAt,
    required this.versionNote,
  });
  final String title;
  final String distributor;
  final String sourceUrl;
  final String retrievedAt;
  final String versionNote;

  /// Attribution line shown with every tafsir (QuranEnc terms: credit source).
  String get attribution =>
      '$title — إصدار مجمع الملك فهد لطباعة المصحف الشريف — المصدر: $distributor';
}

class Tafsir {
  Tafsir._(this.meta, this._entries);
  final TafsirMeta meta;
  final Map<int, TafsirEntry> _entries;

  int get count => _entries.length;

  static Tafsir parse(String jsonText) {
    final root = jsonDecode(jsonText) as Map<String, dynamic>;
    final m = root['meta'] as Map<String, dynamic>;
    final suras = root['suras'] as Map<String, dynamic>;
    final entries = <int, TafsirEntry>{};
    for (final s in suras.values) {
      for (final r in (s as Map<String, dynamic>)['result'] as List) {
        final e = r as Map<String, dynamic>;
        final sura = int.parse('${e['sura']}');
        final aya = int.parse('${e['aya']}');
        entries[sura * 1000 + aya] = TafsirEntry(
            sura, aya, '${e['arabic_text']}', '${e['translation']}');
      }
    }
    return Tafsir._(
      TafsirMeta(
        title: '${m['title']}',
        distributor: '${m['distributor']}',
        sourceUrl: '${m['sourceUrl']}',
        retrievedAt: '${m['retrievedAt']}',
        versionNote: '${m['versionNote']}',
      ),
      entries,
    );
  }

  TafsirEntry? of(int sura, int aya) => _entries[sura * 1000 + aya];
}
