/// Quran text + structure, parsed at runtime from the unmodified Tanzil files.
/// The text is never edited by the app; see assets/data/SOURCES.json.
class Ayah {
  const Ayah(this.sura, this.aya, this.text);
  final int sura;
  final int aya;
  final String text;

  /// 1-based sequential index 1..6236.
  int get key => sura * 1000 + aya;
}

class SuraInfo {
  const SuraInfo({
    required this.index,
    required this.ayas,
    required this.start,
    required this.name,
    required this.tname,
    required this.ename,
    required this.type,
    required this.order,
    required this.rukus,
  });
  final int index;
  final int ayas;
  final int start;
  final String name;
  final String tname;
  final String ename;
  final String type;
  final int order;
  final int rukus;
  bool get isMeccan => type == 'Meccan';
}

class Marker {
  const Marker(this.index, this.sura, this.aya);
  final int index;
  final int sura;
  final int aya;
}

class Sajda {
  const Sajda(this.sura, this.aya, this.type);
  final int sura;
  final int aya;
  final String type;
}

/// A mushaf page: the first ayah and (inclusive) the last ayah.
class MushafPage {
  const MushafPage(this.number, this.first, this.last);
  final int number;
  final Ayah first;
  final Ayah last;
}

class QuranData {
  QuranData._(this.ayat, this.suras, this.juz, this.hizbQuarters, this.pageStarts,
      this.sajdas, this._byKey, this._flat);

  final List<Ayah> ayat; // in mushaf order, length 6236
  final List<SuraInfo> suras; // 114
  final List<Marker> juz; // 30
  final List<Marker> hizbQuarters; // 240
  final List<Marker> pageStarts; // 604
  final List<Sajda> sajdas;
  final Map<int, Ayah> _byKey;
  final Map<int, int> _flat; // key -> position in [ayat]

  static const int ayahCount = 6236;
  static const int suraCount = 114;
  static const int pageCount = 604;
  static const int juzCount = 30;

  /// Parses `sura|aya|text` lines (ignoring `#` comment lines and blanks) and
  /// the Tanzil `quran-data.xml` metadata.
  static QuranData parse(String textFile, String xml) {
    final ayat = <Ayah>[];
    final re = RegExp(r'^(\d+)\|(\d+)\|(.*)$');
    for (final line in textFile.split('\n')) {
      final l = line.trimRight();
      if (l.isEmpty || l.startsWith('#')) continue;
      final m = re.firstMatch(l);
      if (m == null) continue;
      ayat.add(Ayah(int.parse(m.group(1)!), int.parse(m.group(2)!), m.group(3)!));
    }
    final byKey = <int, Ayah>{};
    final flat = <int, int>{};
    for (var i = 0; i < ayat.length; i++) {
      byKey[ayat[i].key] = ayat[i];
      flat[ayat[i].key] = i;
    }

    final suras = <SuraInfo>[];
    final juz = <Marker>[];
    final quarters = <Marker>[];
    final pages = <Marker>[];
    final sajdas = <Sajda>[];
    final tag = RegExp(r'<(sura|juz|quarter|page|sajda)\b([^>]*)/>');
    final attr = RegExp(r'(\w+)="([^"]*)"');
    for (final m in tag.allMatches(xml)) {
      final a = {for (final x in attr.allMatches(m.group(2)!)) x.group(1)!: x.group(2)!};
      int i(String k) => int.parse(a[k]!);
      switch (m.group(1)) {
        case 'sura':
          suras.add(SuraInfo(
            index: i('index'), ayas: i('ayas'), start: i('start'),
            name: a['name']!, tname: a['tname']!, ename: a['ename']!,
            type: a['type']!, order: i('order'), rukus: i('rukus'),
          ));
        case 'juz':
          juz.add(Marker(i('index'), i('sura'), i('aya')));
        case 'quarter':
          quarters.add(Marker(i('index'), i('sura'), i('aya')));
        case 'page':
          pages.add(Marker(i('index'), i('sura'), i('aya')));
        case 'sajda':
          sajdas.add(Sajda(i('sura'), i('aya'), a['type'] ?? ''));
      }
    }
    return QuranData._(ayat, suras, juz, quarters, pages, sajdas, byKey, flat);
  }

  Ayah? ayah(int sura, int aya) => _byKey[sura * 1000 + aya];

  SuraInfo sura(int index) => suras[index - 1];

  List<Ayah> ayatOfSura(int sura) =>
      ayat.where((a) => a.sura == sura).toList(growable: false);

  /// Position (0-based) of an ayah in mushaf order.
  int positionOf(int sura, int aya) => _flat[sura * 1000 + aya] ?? -1;

  /// Page (1..604) containing the ayah.
  int pageOf(int sura, int aya) {
    final pos = positionOf(sura, aya);
    if (pos < 0) return -1;
    var lo = 0, hi = pageStarts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      final s = pageStarts[mid];
      if (positionOf(s.sura, s.aya) <= pos) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return pageStarts[lo].index;
  }

  /// Ayat on a page (1..604), in order.
  List<Ayah> ayatOfPage(int page) {
    assert(page >= 1 && page <= pageStarts.length);
    final s = pageStarts[page - 1];
    final from = positionOf(s.sura, s.aya);
    final to = page < pageStarts.length
        ? positionOf(pageStarts[page].sura, pageStarts[page].aya)
        : ayat.length;
    return ayat.sublist(from, to);
  }

  MushafPage pageInfo(int page) {
    final list = ayatOfPage(page);
    return MushafPage(page, list.first, list.last);
  }

  int juzOf(int sura, int aya) => _markerOf(juz, sura, aya);

  /// Hizb quarter (1..240).
  int quarterOf(int sura, int aya) => _markerOf(hizbQuarters, sura, aya);

  /// Hizb (1..60).
  int hizbOf(int sura, int aya) => (quarterOf(sura, aya) - 1) ~/ 4 + 1;

  int _markerOf(List<Marker> markers, int sura, int aya) {
    final pos = positionOf(sura, aya);
    var res = markers.first.index;
    for (final m in markers) {
      if (positionOf(m.sura, m.aya) <= pos) {
        res = m.index;
      } else {
        break;
      }
    }
    return res;
  }

  /// First page of a sura / juz.
  int pageOfSura(int sura) => pageOf(sura, 1);
  int pageOfJuz(int juzIndex) =>
      pageOf(juz[juzIndex - 1].sura, juz[juzIndex - 1].aya);

  /// Ayat containing [query] (plain substring, diacritics-insensitive).
  List<Ayah> search(String query, {int limit = 100}) {
    final q = normalize(query);
    if (q.isEmpty) return const [];
    final out = <Ayah>[];
    for (final a in ayat) {
      if (normalize(a.text).contains(q)) {
        out.add(a);
        if (out.length >= limit) break;
      }
    }
    return out;
  }

  /// Search helper only (never used for display): strips tashkeel/Quranic marks
  /// and unifies alef/yaa/taa-marbuta variants.
  static String normalize(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if ((r >= 0x064B && r <= 0x065F) ||
          (r >= 0x0610 && r <= 0x061A) ||
          (r >= 0x06D6 && r <= 0x06ED) ||
          r == 0x0670 || r == 0x0640 || r == 0x08D3) {
        continue;
      }
      switch (r) {
        case 0x0671 || 0x0622 || 0x0623 || 0x0625:
          b.writeCharCode(0x0627);
        case 0x0649 || 0x06CC:
          b.writeCharCode(0x064A);
        case 0x0629:
          b.writeCharCode(0x0647);
        default:
          b.writeCharCode(r);
      }
    }
    return b.toString().trim();
  }
}
