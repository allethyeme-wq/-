import 'dart:convert';

import 'package:flutter/material.dart';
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
                          builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _NameDetail(n, b)),
                        )),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                          child: Row(children: <Widget>[
                            Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.10), shape: BoxShape.circle),
                              child: Text(arabicIndex(b.names.indexOf(n) + 1),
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

class _NameDetail extends StatelessWidget {
  const _NameDetail(this.n, this.b);
  final QuranName n;
  final NamesBundle b;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      Text(n.meaning, key: const ValueKey('name-meaning'), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
    ];
    if (n.state.isNotEmpty || n.note.isNotEmpty) {
      children.add(Card(
        key: const ValueKey('name-note'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text('${n.state == 'disputed' ? 'مختلف في عدّه اسماً. ' : n.state == 'reserved' ? 'مع تحفظ علمي. ' : ''}${n.note}'),
        ),
      ));
    }
    if (n.fromQuran) {
      final verse = b.data.ayah(n.sura!, n.aya!);
      final tafsir = b.tafsir.of(n.sura!, n.aya!);
      children.addAll(<Widget>[
        Text('الدليل: سورة ${b.data.sura(n.sura!).name}، الآية ${n.aya} (نص Tanzil)', key: const ValueKey('name-ref')),
        const SizedBox(height: 8),
        Text(verse?.text ?? '', key: const ValueKey('name-verse'),
            style: const TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 24, height: 2)),
        const Divider(height: 32),
        const Text('تفسير الآية:', style: TextStyle(fontWeight: FontWeight.bold)),
        Text(tafsir?.text ?? 'لا يتوفر تفسير لهذه الآية.', key: const ValueKey('name-tafsir')),
        const SizedBox(height: 8),
        Text(b.tafsir.meta.attribution, style: Theme.of(context).textTheme.bodySmall),
      ]);
    } else {
      children.addAll(<Widget>[
        Text('الدليل من السنة: ${n.evidence}', key: const ValueKey('name-ref')),
        Text('الدرجة: ${n.grade}', key: const ValueKey('name-grade')),
      ]);
    }
    children.addAll(const <Widget>[SizedBox(height: 16), Text(kNamesDisclaimer)]);
    return Scaffold(appBar: AppBar(title: Text(n.name)), body: ListView(padding: const EdgeInsets.all(16), children: children));
  }
}

/// 1 -> ١ (Arabic-Indic digits) for the list badge.
String arabicIndex(int n) => n.toString().split('').map((c) => String.fromCharCode(0x0660 + int.parse(c))).join();
