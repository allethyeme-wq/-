import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One dhikr. Only items marked `verified` (text, tashkeel, source and takhrij
/// reviewed) are ever shown; anything else stays "under review" and hidden.
class Dhikr {
  const Dhikr({
    required this.id,
    required this.text,
    required this.count,
    required this.source,
    this.takhrij = '',
    this.grade = '',
    this.verified = false,
  });
  final String id;
  final String text;
  final int count;
  final String source;
  final String takhrij;
  final String grade;
  final bool verified;
}

class AdhkarChapter {
  const AdhkarChapter(this.id, this.title, this.items);
  final String id;
  final String title;
  final List<Dhikr> items;
}

List<AdhkarChapter> parseAdhkar(String json) {
  final raw = jsonDecode(json) as Map<String, dynamic>;
  final chapters = <AdhkarChapter>[];
  for (final c in (raw['chapters'] as List? ?? const <Object>[])) {
    final m = c as Map<String, dynamic>;
    final items = <Dhikr>[
      for (final e in (m['items'] as List? ?? const <Object>[]))
        if ((e as Map)['verified'] == true)
          Dhikr(
            id: '${e['id']}',
            text: '${e['text']}',
            count: (e['count'] as num?)?.toInt() ?? 1,
            source: '${e['source'] ?? ''}',
            takhrij: '${e['takhrij'] ?? ''}',
            grade: '${e['grade'] ?? ''}',
            verified: true,
          ),
    ];
    if (items.isNotEmpty) chapters.add(AdhkarChapter('${m['id']}', '${m['title']}', items));
  }
  return chapters;
}

Future<List<AdhkarChapter>> loadAdhkar() async => parseAdhkar(await rootBundle.loadString('assets/data/adhkar.json'));

String _dayKey(DateTime d) => '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

/// Favorites and per-day progress, saved locally (works offline).
class AdhkarStore {
  AdhkarStore(this.prefs, {DateTime Function()? now}) : _now = now ?? DateTime.now;
  final SharedPreferences prefs;
  final DateTime Function() _now;
  static const String _fav = 'adhkar.fav';

  Set<String> get favorites => (prefs.getStringList(_fav) ?? <String>[]).toSet();
  Future<void> toggleFavorite(String id) {
    final s = favorites;
    s.contains(id) ? s.remove(id) : s.add(id);
    return prefs.setStringList(_fav, s.toList());
  }

  String _k(String id) => 'adhkar.progress.${_dayKey(_now())}.$id';
  int progress(String id) => prefs.getInt(_k(id)) ?? 0;
  Future<int> tap(String id, int target) async {
    final v = progress(id);
    if (v >= target) return v;
    await prefs.setInt(_k(id), v + 1);
    return v + 1;
  }

  Future<void> reset(String id) => prefs.remove(_k(id));
}

class AdhkarPage extends StatefulWidget {
  const AdhkarPage({super.key, required this.prefs, this.loader, this.now});
  final SharedPreferences prefs;
  final Future<List<AdhkarChapter>> Function()? loader;
  final DateTime Function()? now;

  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}

class _AdhkarPageState extends State<AdhkarPage> {
  late final Future<List<AdhkarChapter>> _f = (widget.loader ?? loadAdhkar)();
  late final AdhkarStore _store = AdhkarStore(widget.prefs, now: widget.now);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الأذكار')),
        body: FutureBuilder<List<AdhkarChapter>>(
          future: _f,
          builder: (context, snap) {
            if (snap.hasError) return const Center(child: Text('تعذّر تحميل البيانات'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final chapters = snap.data!;
            if (chapters.isEmpty) {
              final pal = context.mishkat.palette;
              final tt = Theme.of(context).textTheme;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(color: pal.primary.withValues(alpha: 0.10), shape: BoxShape.circle),
                      child: Icon(Icons.verified_outlined, size: 44, color: pal.primary),
                    ),
                    const SizedBox(height: 20),
                    Text('الأذكار قيد التوثيق', style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Text('الأذكار قيد المراجعة والتوثيق، ولن يظهر نص قبل التحقق من نصه وتشكيله وتخريجه.',
                        key: const ValueKey('adhkar-pending'),
                        textAlign: TextAlign.center,
                        style: tt.bodyMedium?.copyWith(color: pal.textSecondary, height: 1.7)),
                  ]),
                ),
              );
            }
            return ListView(children: <Widget>[
              for (final c in chapters)
                ListTile(
                  key: ValueKey('chapter-${c.id}'),
                  title: Text(c.title),
                  subtitle: Text('${c.items.length} ذكر'),
                  onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                    builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _ChapterPage(c, _store)),
                  )),
                ),
            ]);
          },
        ),
      );
}

class _ChapterPage extends StatefulWidget {
  const _ChapterPage(this.chapter, this.store);
  final AdhkarChapter chapter;
  final AdhkarStore store;
  @override
  State<_ChapterPage> createState() => _ChapterPageState();
}

class _ChapterPageState extends State<_ChapterPage> {
  @override
  Widget build(BuildContext context) {
    final fav = widget.store.favorites;
    return Scaffold(
      appBar: AppBar(title: Text(widget.chapter.title)),
      body: ListView(padding: const EdgeInsets.all(12), children: <Widget>[
        for (final d in widget.chapter.items)
          Card(
            key: ValueKey('dhikr-${d.id}'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text(d.text, style: const TextStyle(fontSize: 20, height: 1.9)),
                const SizedBox(height: 8),
                Text('المصدر: ${d.source}', style: Theme.of(context).textTheme.bodySmall),
                if (d.takhrij.isNotEmpty) Text('التخريج: ${d.takhrij}', style: Theme.of(context).textTheme.bodySmall),
                if (d.grade.isNotEmpty) Text('الدرجة: ${d.grade}', style: Theme.of(context).textTheme.bodySmall),
                Row(children: <Widget>[
                  FilledButton(
                    key: ValueKey('tap-${d.id}'),
                    onPressed: () async {
                      await widget.store.tap(d.id, d.count);
                      HapticFeedback.selectionClick();
                      setState(() {});
                    },
                    child: Text('${widget.store.progress(d.id)} / ${d.count}', key: ValueKey('count-${d.id}')),
                  ),
                  IconButton(
                    key: ValueKey('reset-${d.id}'),
                    tooltip: 'إعادة',
                    icon: const Icon(Icons.refresh),
                    onPressed: () async {
                      await widget.store.reset(d.id);
                      setState(() {});
                    },
                  ),
                  IconButton(
                    key: ValueKey('favd-${d.id}'),
                    icon: Icon(fav.contains(d.id) ? Icons.favorite : Icons.favorite_border),
                    onPressed: () async {
                      await widget.store.toggleFavorite(d.id);
                      setState(() {});
                    },
                  ),
                ]),
              ]),
            ),
          ),
      ]),
    );
  }
}
