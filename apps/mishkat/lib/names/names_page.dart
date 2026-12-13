import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_loader.dart';

/// A name that appears in the Quran, with the verse it is documented from.
/// Only the name and the sura:aya reference are stored here; the verse text
/// (Tanzil) and its tafsir (Muyassar, QuranEnc) are read unmodified from the
/// bundled Quran files.
class QuranName {
  const QuranName(this.name, this.sura, this.aya);
  final String name;
  final int sura;
  final int aya;
}

class NamesBundle {
  const NamesBundle(this.names, this.data, this.tafsir);
  final List<QuranName> names;
  final QuranData data;
  final Tafsir tafsir;
}

Future<NamesBundle> loadNamesBundle() async {
  final raw = jsonDecode(await rootBundle.loadString('assets/data/names_quran.json')) as Map<String, dynamic>;
  final names = <QuranName>[
    for (final e in raw['names'] as List)
      QuranName('${(e as Map)['name']}', e['sura'] as int, e['aya'] as int),
  ];
  final (data, tafsir) = await loadQuranAssets();
  return NamesBundle(names, data, tafsir);
}

const String kNamesDisclaimer =
    'هذه ليست قائمة الأسماء التسعة والتسعين ولا حصراً لأسماء الله الحسنى، ولا يُدّعى فيها اتفاق العلماء على عدد أو ترتيب. '
    'هي أسماء وردت في القرآن الكريم، وكل اسم موثّق بآية. الشرح المعروض هو تفسير الآية كما ورد في «التفسير الميسر» '
    'ولا يُعدّ تعريفاً للاسم ولا مصدراً لحصر الأسماء.';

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
      appBar: AppBar(title: const Text('الأسماء الواردة في القرآن'), actions: <Widget>[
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
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(kNamesDisclaimer, key: ValueKey('names-disclaimer')),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: shown.length,
                itemBuilder: (_, i) {
                  final n = shown[i];
                  final info = b.data.sura(n.sura);
                  return ListTile(
                    key: ValueKey('name-${n.name}'),
                    title: Text(n.name),
                    subtitle: Text('${info.name} : ${n.aya}'),
                    trailing: IconButton(
                      key: ValueKey('fav-${n.name}'),
                      icon: Icon(_fav.contains(n.name) ? Icons.favorite : Icons.favorite_border),
                      onPressed: () => _toggle(n.name),
                    ),
                    onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _NameDetail(n, b)),
                    )),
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
    final verse = b.data.ayah(n.sura, n.aya);
    final tafsir = b.tafsir.of(n.sura, n.aya);
    final sura = b.data.sura(n.sura);
    return Scaffold(
      appBar: AppBar(title: Text(n.name)),
      body: ListView(padding: const EdgeInsets.all(16), children: <Widget>[
        Text('الإحالة: سورة ${sura.name}، الآية ${n.aya} (نص Tanzil)', key: const ValueKey('name-ref')),
        const SizedBox(height: 12),
        Text(verse?.text ?? '', key: const ValueKey('name-verse'),
            style: const TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 24, height: 2)),
        const Divider(height: 32),
        const Text('تفسير الآية:', style: TextStyle(fontWeight: FontWeight.bold)),
        Text(tafsir?.text ?? 'لا يتوفر تفسير لهذه الآية.', key: const ValueKey('name-tafsir')),
        const SizedBox(height: 8),
        Text(b.tafsir.meta.attribution, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
        const Text(kNamesDisclaimer),
      ]),
    );
  }
}
