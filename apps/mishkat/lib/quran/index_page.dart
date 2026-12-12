import 'package:flutter/material.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

import 'quran_store.dart';
import 'quran_ui_helpers.dart';

/// Index: surahs, juz, hizb, pages and the saved bookmarks/favorites.
/// Pops with the mushaf page number to open.
class IndexPage extends StatelessWidget {
  const IndexPage({super.key, required this.store});
  final QuranStore store;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الفهرس'),
          bottom: const TabBar(isScrollable: true, tabs: <Widget>[
            Tab(text: 'السور'),
            Tab(text: 'الأجزاء'),
            Tab(text: 'الأحزاب'),
            Tab(text: 'الصفحات'),
            Tab(text: 'المحفوظات'),
          ]),
        ),
        body: TabBarView(children: <Widget>[
          _suras(context),
          _juz(context),
          _hizb(context),
          _pagesGrid(context),
          _saved(context),
        ]),
      ),
    );
  }

  void _open(BuildContext c, int page) => Navigator.of(c).pop(page);

  Widget _suras(BuildContext context) {
    final d = store.data;
    return ListView.builder(
      key: const ValueKey('index-suras'),
      itemCount: d.suras.length,
      itemBuilder: (_, i) {
        final s = d.suras[i];
        return ListTile(
          key: ValueKey('sura-${s.index}'),
          leading: CircleAvatar(child: Text(arabicDigits(s.index))),
          title: Text(s.name),
          subtitle: Text('${s.isMeccan ? 'مكية' : 'مدنية'} — ${arabicDigits(s.ayas)} آية'),
          trailing: Text('ص ${arabicDigits(d.pageOfSura(s.index))}'),
          onTap: () => _open(context, d.pageOfSura(s.index)),
        );
      },
    );
  }

  Widget _juz(BuildContext context) {
    final d = store.data;
    return ListView.builder(
      key: const ValueKey('index-juz'),
      itemCount: d.juz.length,
      itemBuilder: (_, i) {
        final j = d.juz[i];
        final page = d.pageOfJuz(j.index);
        return ListTile(
          key: ValueKey('juz-${j.index}'),
          title: Text('الجزء ${arabicDigits(j.index)}'),
          subtitle: Text('${d.sura(j.sura).name} — الآية ${arabicDigits(j.aya)}'),
          trailing: Text('ص ${arabicDigits(page)}'),
          onTap: () => _open(context, page),
        );
      },
    );
  }

  Widget _hizb(BuildContext context) {
    final d = store.data;
    return ListView.builder(
      key: const ValueKey('index-hizb'),
      itemCount: 60,
      itemBuilder: (_, i) {
        final q = d.hizbQuarters[i * 4];
        final page = d.pageOf(q.sura, q.aya);
        return ListTile(
          key: ValueKey('hizb-${i + 1}'),
          title: Text('الحزب ${arabicDigits(i + 1)}'),
          subtitle: Text('${d.sura(q.sura).name} — الآية ${arabicDigits(q.aya)}'),
          trailing: Text('ص ${arabicDigits(page)}'),
          onTap: () => _open(context, page),
        );
      },
    );
  }

  Widget _pagesGrid(BuildContext context) {
    return GridView.builder(
      key: const ValueKey('index-pages'),
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 64),
      itemCount: QuranData.pageCount,
      itemBuilder: (_, i) => Padding(
        padding: const EdgeInsets.all(3),
        child: OutlinedButton(
          key: ValueKey('pg-${i + 1}'),
          style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => _open(context, i + 1),
          child: Text(arabicDigits(i + 1)),
        ),
      ),
    );
  }

  Widget _saved(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final d = store.data;
        Widget group(String title, List<AyahRef> refs, String prefix) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(title, style: Theme.of(context).textTheme.titleMedium),
            ),
            if (refs.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('لا شيء بعد.')),
            for (final r in refs)
              ListTile(
                key: ValueKey('$prefix-${r.key}'),
                title: Text('سورة ${d.sura(r.sura).name} — الآية ${arabicDigits(r.aya)}'),
                subtitle: Text(d.ayah(r.sura, r.aya)!.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text('ص ${arabicDigits(d.pageOf(r.sura, r.aya))}'),
                onTap: () => _open(context, d.pageOf(r.sura, r.aya)),
              ),
          ]);
        }

        return ListView(children: <Widget>[
          group('العلامات المرجعية', store.bookmarks, 'bm'),
          group('المفضلة', store.favorites, 'fav'),
        ]);
      },
    );
  }
}
