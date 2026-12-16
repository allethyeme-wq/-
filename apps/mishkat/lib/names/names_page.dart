import 'dart:convert';

import 'package:flutter/material.dart';
import '../ui/mishkat_ui.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_loader.dart';

/// One entry of the 99-name list. Quran evidence is a sura:aya whose verse text
/// (Tanzil) and tafsir (Muyassar, QuranEnc) are read unmodified from the bundled
/// Quran files; Sunnah evidence is a reference string with the graders' grade.
class QuranName {
  const QuranName(this.name, this.sura, this.aya,
      {this.evidence = '', this.grade = '', this.state = '', this.note = '', this.meaning = ''});
  final String name;
  final int? sura;
  final int? aya;
  final String evidence;
  final String grade;
  final String state; // '', 'disputed', 'reserved'
  final String note;
  final String meaning;
  bool get fromQuran => sura != null;
}

class NamesBundle {
  const NamesBundle(this.names, this.data, this.tafsir, {this.basis = ''});
  final List<QuranName> names;
  final QuranData data;
  final Tafsir tafsir;
  final String basis;
}

List<QuranName> parseNames(String json) {
  final raw = jsonDecode(json) as Map<String, dynamic>;
  return <QuranName>[
    for (final e in raw['names'] as List)
      QuranName('${(e as Map)['name']}', e['sura'] as int?, e['aya'] as int?,
          evidence: '${e['evidence'] ?? ''}',
          grade: '${e['grade'] ?? ''}',
          state: '${e['state'] ?? ''}',
          note: '${e['note'] ?? ''}',
          meaning: '${e['meaning'] ?? ''}'),
  ];
}

Future<NamesBundle> loadNamesBundle() async {
  final names = parseNames(await rootBundle.loadString('assets/data/names_99.json'));
  final (data, tafsir) = await loadQuranAssets();
  return NamesBundle(names, data, tafsir);
}

const String kNamesDisclaimer =
    'هذه القائمة اجتهاد في جمع تسعة وتسعين اسماً اعتماداً على قائمة الشيخ ابن عثيمين في «القواعد المثلى»، '
    'وليست حصراً لجميع أسماء الله ولا القائمة النبوية المعيّنة؛ فالحديث الصحيح لم يعيّن الأسماء. '
    'لكل اسم دليله ودرجته، وما اختُلف في عدّه اسماً أو تردّد فيه العلماء مُنبَّه عليه. '
    'المعنى المعروض موجز بصياغة تعليمية، وتفسير الآية من «التفسير الميسر» وليس مصدراً لحصر الأسماء.';

class NamesPage extends StatefulWidget {
  const NamesPage({super.key, required this.prefs, this.loader});
  final SharedPreferences prefs;
  final Future<NamesBundle> Function()? loader;

  @override
  State<NamesPage> createState() => _NamesPageState();
}

class _NamesPageState extends State<NamesPage> {
  static const String _kFav = 'names.fav';
  late final Future<NamesBundle> _bundle = (widget.loader ?? loadNamesBundle)();
  String _q = '';
  bool _favOnly = false;
  late final Set<String> _fav = (widget.prefs.getStringList(_kFav) ?? <String>[]).toSet();

  void _toggle(String n) {
    setState(() => _fav.contains(n) ? _fav.remove(n) : _fav.add(n));
    widget.prefs.setStringList(_kFav, _fav.toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('أسماء الله الحسنى'), actions: <Widget>[
        IconButton(
          key: const ValueKey('names-fav-filter'),
          tooltip: 'المفضلة',
          icon: Icon(_favOnly ? Icons.favorite : Icons.favorite_border),
          onPressed: () => setState(() => _favOnly = !_favOnly),
        ),
      ]),
      body: FutureBuilder<NamesBundle>(
        future: _bundle,
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text('تعذّر تحميل البيانات'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final b = snap.data!;
          final q = QuranData.normalize(_q.trim());
          final shown = b.names
              .where((n) => (!_favOnly || _fav.contains(n.name)) && (q.isEmpty || QuranData.normalize(n.name).contains(q)))
              .toList();
          return Column(children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: TextField(
                key: const ValueKey('names-search'),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ابحث في الأسماء'),
                onChanged: (v) => setState(() => _q = v),
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.mishkat.palette.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.mishkat.palette.accent.withValues(alpha: 0.5)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Icon(Icons.info_outline, size: 18, color: context.mishkat.palette.textSecondary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(kNamesDisclaimer,
                      key: ValueKey('names-disclaimer'), style: TextStyle(fontSize: 12.5, height: 1.6)),
                ),
              ]),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final n = shown[i];
                  final p = context.mishkat.palette;
                  final tt = Theme.of(context).textTheme;
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                    child: Material(
                      key: ValueKey('name-${n.name}'),
                      color: p.surface,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.outline)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                          builder: (_) => Directionality(
                              textDirection: TextDirection.rtl,
                              child: _NameDetail(n, b, fav: _fav.contains, onToggleFav: _toggle)),
                        )),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                          child: Row(children: <Widget>[
                            Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.10), shape: BoxShape.circle),
                              child: Text('${b.names.indexOf(n) + 1}',
                                  style: tt.labelLarge?.copyWith(color: p.primary, fontWeight: FontWeight.w700)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                                Text(n.name, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                                Text(n.fromQuran ? '${b.data.sura(n.sura!).name} : ${n.aya}' : 'السنة: ${n.evidence}',
                                    style: tt.bodySmall?.copyWith(color: p.textSecondary)),
                              ]),
                            ),
                            IconButton(
                              key: ValueKey('fav-${n.name}'),
                              icon: Icon(_fav.contains(n.name) ? Icons.favorite : Icons.favorite_border,
                                  color: _fav.contains(n.name) ? p.primary : p.textSecondary),
                              onPressed: () => _toggle(n.name),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _NameDetail extends StatefulWidget {
  const _NameDetail(this.n, this.b, {required this.fav, required this.onToggleFav});
  final QuranName n;
  final NamesBundle b;
  final bool Function(String) fav;
  final void Function(String) onToggleFav;

  @override
  State<_NameDetail> createState() => _NameDetailState();
}

class _NameDetailState extends State<_NameDetail> {
  late final PageController _pc = PageController(initialPage: widget.b.names.indexOf(widget.n));
  late int _i = widget.b.names.indexOf(widget.n);

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _go(int d) {
    final t = (_i + d).clamp(0, widget.b.names.length - 1);
    _pc.animateToPage(t, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final names = widget.b.names;
    final n = names[_i];
    return Scaffold(
      appBar: AppBar(
        title: Text(n.name),
        actions: <Widget>[
          IconButton(
            key: const ValueKey('name-fav'),
            icon: Icon(widget.fav(n.name) ? Icons.favorite : Icons.favorite_border, color: widget.fav(n.name) ? p.primary : null),
            onPressed: () {
              widget.onToggleFav(n.name);
              setState(() {});
            },
          ),
        ],
      ),
      body: Column(children: <Widget>[
        Expanded(
          child: PageView.builder(
            key: const ValueKey('name-pages'),
            controller: _pc,
            itemCount: names.length,
            onPageChanged: (v) => setState(() => _i = v),
            itemBuilder: (_, i) => _NameBody(names[i], i, widget.b),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(children: <Widget>[
              IconButton.filledTonal(key: const ValueKey('name-next'), tooltip: 'التالي', onPressed: _i < names.length - 1 ? () => _go(1) : null, icon: const Icon(Icons.chevron_right)),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                  Text('${_i + 1} / ${names.length}', key: const ValueKey('name-position'), style: Theme.of(context).textTheme.labelLarge?.copyWith(color: p.textSecondary)),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (_i + 1) / names.length, minHeight: 5)),
                  ),
                ]),
              ),
              IconButton.filledTonal(key: const ValueKey('name-prev'), tooltip: 'السابق', onPressed: _i > 0 ? () => _go(-1) : null, icon: const Icon(Icons.chevron_left)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _NameBody extends StatelessWidget {
  const _NameBody(this.n, this.index, this.b);
  final QuranName n;
  final int index;
  final NamesBundle b;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final cards = <Widget>[
      HeroPanel(
        minHeight: 190,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
          StatusChip('الاسم ${index + 1} من ${b.names.length}', icon: Icons.auto_awesome, tone: ChipTone.neutral),
          const SizedBox(height: 14),
          Text(n.name, key: ValueKey('name-title-$index'), textAlign: TextAlign.center, style: tt.displaySmall?.copyWith(color: p.onPrimary, fontWeight: FontWeight.w700, height: 1.3)),
          const SizedBox(height: 10),
          Text(n.fromQuran ? 'ورد في القرآن الكريم' : 'ورد في السنة', style: tt.bodyMedium?.copyWith(color: p.onPrimary.withValues(alpha: 0.85))),
        ]),
      ),
      const SizedBox(height: 14),
      SectionCard(
        title: 'المعنى',
        icon: Icons.lightbulb_outline,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
          Text(n.meaning, key: const ValueKey('name-meaning'), style: tt.titleLarge?.copyWith(height: 1.9, fontSize: 20, fontWeight: FontWeight.w500, color: p.textPrimary)),
          const SizedBox(height: 12),
          const StatusChip('المعنى قيد المراجعة الشرعية', icon: Icons.fact_check_outlined, tone: ChipTone.warn),
        ]),
      ),
    ];
    if (n.state.isNotEmpty || n.note.isNotEmpty) {
      cards.addAll(<Widget>[
        const SizedBox(height: 12),
        SectionCard(
          key: const ValueKey('name-note'),
          accent: true,
          icon: Icons.info_outline,
          title: n.state == 'disputed' ? 'مختلف في عدّه اسماً' : n.state == 'reserved' ? 'مع تحفظ علمي' : 'ملاحظة',
          child: Text(n.note, style: tt.bodyMedium?.copyWith(height: 1.7)),
        ),
      ]);
    }
    if (n.fromQuran) {
      final verse = b.data.ayah(n.sura!, n.aya!);
      final tafsir = b.tafsir.of(n.sura!, n.aya!);
      cards.addAll(<Widget>[
        const SizedBox(height: 12),
        SectionCard(
          title: 'الدليل من القرآن',
          icon: Icons.menu_book_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text('سورة ${b.data.sura(n.sura!).name}، الآية ${n.aya} (نص Tanzil)', key: const ValueKey('name-ref'), style: tt.labelLarge?.copyWith(color: p.textSecondary)),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(18)),
              child: Text(verse?.text ?? '', key: const ValueKey('name-verse'), textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 27, height: 2.1)),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'تفسير الآية',
          icon: Icons.subject,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text(tafsir?.text ?? 'لا يتوفر تفسير لهذه الآية.', key: const ValueKey('name-tafsir'), style: tt.bodyLarge?.copyWith(height: 2.0, fontSize: 16.5)),
            const SizedBox(height: 10),
            Divider(height: 1, color: p.outline),
            const SizedBox(height: 8),
            Row(children: <Widget>[Icon(Icons.source_outlined, size: 15, color: p.textSecondary), const SizedBox(width: 6), Expanded(child: Text(b.tafsir.meta.attribution, style: tt.bodySmall?.copyWith(color: p.textSecondary, height: 1.6)))]),
          ]),
        ),
      ]);
    } else {
      cards.addAll(<Widget>[
        const SizedBox(height: 12),
        SectionCard(
          title: 'الدليل من السنة',
          icon: Icons.format_quote,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Text('الدليل من السنة: ${n.evidence}', key: const ValueKey('name-ref'), style: tt.bodyLarge?.copyWith(height: 1.9, fontSize: 16)),
            const SizedBox(height: 10),
            Text('الدرجة: ${n.grade}', key: const ValueKey('name-grade'), style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
          ]),
        ),
      ]);
    }
    cards.addAll(<Widget>[
      const SizedBox(height: 12),
      SectionCard(accent: true, icon: Icons.verified_outlined, title: 'تنبيه', child: Text(kNamesDisclaimer, style: tt.bodySmall?.copyWith(height: 1.7))),
      const SizedBox(height: 8),
    ]);
    return ListView(padding: const EdgeInsets.all(16), children: <Widget>[for (var i = 0; i < cards.length; i++) FadeSlideIn(index: i ~/ 2, child: cards[i])]);
  }
}
