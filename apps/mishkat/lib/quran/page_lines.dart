import 'dart:convert';

import 'package:mishkat_quran/mishkat_quran.dart';

/// One run of Tanzil tokens of an ayah on a printed line (and whether the ayah-end marker follows it).
class LineSegment {
  const LineSegment(this.sura, this.aya, this.from, this.to, this.endMarker);
  final int sura;
  final int aya;
  final int from; // token index into the ayah's whitespace tokens (inclusive)
  final int to; // exclusive
  final bool endMarker;
}

enum LineKind { suraHeader, basmala, ayah }

class MushafLine {
  const MushafLine(this.kind, {this.sura = 0, this.centered = false, this.segments = const <LineSegment>[]});
  final LineKind kind;
  final int sura;
  final bool centered;
  final List<LineSegment> segments;
}

/// 15-line Madani mushaf layout (numbers only; the text is always Tanzil's, never edited).
/// Pages whose layout could not be matched word-for-word with Tanzil are absent and keep flowing text.
class PageLayout {
  PageLayout._(this._pages, this.source);
  final Map<int, List<MushafLine>> _pages;
  final String source;

  factory PageLayout.parse(String jsonText) {
    final j = json.decode(jsonText) as Map<String, dynamic>;
    final pages = <int, List<MushafLine>>{};
    (j['pages'] as Map<String, dynamic>).forEach((k, v) {
      pages[int.parse(k)] = <MushafLine>[
        for (final l in v as List<dynamic>)
          switch ((l as Map<String, dynamic>)['t']) {
            'h' => MushafLine(LineKind.suraHeader, sura: l['s'] as int),
            'b' => const MushafLine(LineKind.basmala),
            _ => MushafLine(LineKind.ayah, centered: l['c'] == 1, segments: <LineSegment>[
                for (final g in l['g'] as List<dynamic>)
                  LineSegment((g as List<dynamic>)[0] as int, g[1] as int, g[2] as int, g[3] as int, g[4] == 1),
              ]),
          },
      ];
    });
    return PageLayout._(pages, j['source'] as String? ?? '');
  }

  bool has(int page) => _pages.containsKey(page);
  int get pageCount => _pages.length;
  List<MushafLine>? page(int p) => _pages[p];

  /// Text of one segment: exactly the Tanzil tokens of the ayah, joined by a space.
  static String segmentText(QuranData data, LineSegment s) {
    final toks = data.ayah(s.sura, s.aya)!.text.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    return toks.sublist(s.from, s.to.clamp(s.from, toks.length)).join(' ');
  }

  /// The four bismillah words as written in Tanzil (1:1).
  static String basmalaText(QuranData data) =>
      data.ayah(1, 1)!.text.split(RegExp(r'\s+')).take(4).join(' ');
}
