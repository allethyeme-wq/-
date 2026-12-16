import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:share_plus/share_plus.dart';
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
    this.autoMatched = false,
    this.reviewedBy = '',
  });
  /// Name of the human reviewer, when the item was approved through tools/adhkar/apply_review.py.
  final String reviewedBy;
  final String id;
  final String text;
  final int count;
  final String source;
  final String takhrij;
  final String grade;
  final bool verified;

  /// Text matched automatically against open sources; tashkeel still awaits a human reviewer.
  final bool autoMatched;
}

class AdhkarChapter {
  const AdhkarChapter(this.id, this.title, this.items);
  final String id;
  final String title;
  final List<Dhikr> items;
}

/// `verified` (or status "verified") items always show. Items with status "auto" show only when
/// [includeAuto] is true and they carry a source; they are flagged as awaiting tashkeel review.
/// Everything else ("pending") stays hidden.
List<AdhkarChapter> parseAdhkar(String json, {bool includeAuto = false}) {
  final raw = jsonDecode(json) as Map<String, dynamic>;
  final chapters = <AdhkarChapter>[];
  for (final c in (raw['chapters'] as List? ?? const <Object>[])) {
    final m = c as Map<String, dynamic>;
    final items = <Dhikr>[];
    for (final e in (m['items'] as List? ?? const <Object>[])) {
      final x = e as Map;
      final verified = x['verified'] == true || x['status'] == 'verified';
      final auto = !verified && includeAuto && x['status'] == 'auto' && '${x['source'] ?? ''}'.isNotEmpty;
      if (!verified && !auto) continue;
      items.add(Dhikr(
        id: '${x['id']}',
        text: '${x['text']}',
        count: (x['count'] as num?)?.toInt() ?? 1,
        source: '${x['source'] ?? ''}',
        takhrij: '${x['takhrij'] ?? ''}',
        grade: '${x['grade'] ?? ''}',
        verified: verified,
        autoMatched: auto,
        reviewedBy: verified ? '${x['reviewedBy'] ?? ''}' : '',
      ));
    }
    if (items.isNotEmpty) chapters.add(AdhkarChapter('${m['id']}', '${m['title']}', items));
  }
  return chapters;
}

Future<List<AdhkarChapter>> loadAdhkar({bool includeAuto = false}) async =>
    parseAdhkar(await rootBundle.loadString('assets/data/adhkar.json'), includeAuto: includeAuto);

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
  const AdhkarPage({super.key, required this.prefs, this.loader, this.now, this.includeAuto = false, this.config, this.shareText = _defaultShare});
  final RemoteConfig? config;
  final Future<void> Function(String text) shareText;
  static Future<void> _defaultShare(String t) async => Share.share(t);
  final SharedPreferences prefs;
  final bool includeAuto;
  final Future<List<AdhkarChapter>> Function()? loader;
  final DateTime Function()? now;

  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}

class _AdhkarPageState extends State<AdhkarPage> {
  late final Future<List<AdhkarChapter>> _f = (widget.loader ?? () => loadAdhkar(includeAuto: widget.includeAuto))();
  late final AdhkarStore _store = AdhkarStore(widget.prefs, now: widget.now);
  String _query = '';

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
            final pal = context.mishkat.palette;
            final tt = Theme.of(context).textTheme;
            final shown = _query.trim().isEmpty ? chapters : chapters.where((c) => c.title.contains(_query.trim())).toList();
            return ListView(padding: const EdgeInsets.all(16), children: <Widget>[
              if (chapters.length > 6)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    key: const ValueKey('adhkar-search'),
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'ابحث في أبواب الأذكار',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: pal.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: pal.outline)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: pal.outline)),
                    ),
                  ),
                ),
              if (shown.isEmpty)
                Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('لا توجد أبواب مطابقة', key: const ValueKey('adhkar-no-match'), style: tt.bodyMedium))),
              for (final c in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    key: ValueKey('chapter-${c.id}'),
                    color: pal.surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: pal.outline)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                        builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _ChapterPage(c, _store, widget.config, widget.shareText)),
                      )),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(children: <Widget>[
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(color: pal.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)),
                            child: Icon(Icons.wb_twilight, color: pal.primary, size: 28),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                              Text(c.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                              Text(
                                  '${c.items.length} ${c.items.length == 1 ? 'ذكر' : 'أذكار'}'
                                  '${c.items.any((i) => i.autoMatched) ? ' · قيد التدقيق' : ''}',
                                  style: tt.bodySmall?.copyWith(color: pal.textSecondary)),
                            ]),
                          ),
                          Icon(Icons.chevron_left, color: pal.textSecondary),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]);
          },
        ),
      );
}

class _ChapterPage extends StatefulWidget {
  const _ChapterPage(this.chapter, this.store, this.config, this.shareText);
  final RemoteConfig? config;
  final Future<void> Function(String text) shareText;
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
      body: ListView(padding: const EdgeInsets.all(16), children: <Widget>[
        _ChapterProgress(chapter: widget.chapter, store: widget.store),
        for (final d in widget.chapter.items) _card(context, d, fav),
      ]),
    );
  }

  Widget _card(BuildContext context, Dhikr d, Set<String> fav) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final done = widget.store.progress(d.id) >= d.count;
    return Container(
      key: ValueKey('dhikr-${d.id}'),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: done ? p.primary.withValues(alpha: 0.07) : p.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: done ? p.primary : p.outline, width: done ? 1.5 : 1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        if (d.autoMatched)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: p.accent.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
            child: Text('مطابقة آلية للمصدر — تشكيله قيد التدقيق البشري',
                key: ValueKey('auto-${d.id}'), style: tt.labelSmall?.copyWith(color: p.textPrimary)),
          ),
        if (d.reviewedBy.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Text('مراجعة بشرية: ${d.reviewedBy}', key: ValueKey('reviewed-${d.id}'), style: tt.labelSmall?.copyWith(color: p.textPrimary)),
          ),
        Text(d.text, style: tt.titleLarge?.copyWith(fontSize: 22, height: 2.0, fontWeight: FontWeight.w500)),
        const SizedBox(height: 10),
        Text('المصدر: ${d.source}', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
        if (d.takhrij.isNotEmpty) Text('التخريج: ${d.takhrij}', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
        if (d.grade.isNotEmpty) Text('الدرجة: ${d.grade}', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
        const SizedBox(height: 12),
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
          if (done) Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: Icon(Icons.check_circle, color: p.primary)),
          const Spacer(),
          IconButton(
            key: ValueKey('copy-${d.id}'),
            tooltip: 'نسخ',
            icon: const Icon(Icons.copy_outlined),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '${d.text}\n\nالمصدر: ${d.source}'));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
            },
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
          if (widget.config?.buttonVisible('adhkar.share') ?? true)
            IconButton(
              key: ValueKey('share-${d.id}'),
              tooltip: 'مشاركة',
              icon: const Icon(Icons.ios_share),
              onPressed: () => widget.shareText('${d.text}\n\nالمصدر: ${d.source}'),
            ),
          if (widget.config?.buttonVisible('adhkar.favorite') ?? true)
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
    );
  }
}

class _ChapterProgress extends StatelessWidget {
  const _ChapterProgress({required this.chapter, required this.store});
  final AdhkarChapter chapter;
  final AdhkarStore store;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final done = chapter.items.where((d) => store.progress(d.id) >= d.count).length;
    final total = chapter.items.length;
    return Container(
      key: const ValueKey('chapter-progress'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: <Color>[p.primary, p.primaryEnd]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        Text('تقدّم اليوم: $done من $total', style: tt.titleMedium?.copyWith(color: p.onPrimary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: 8,
            color: p.onPrimary,
            backgroundColor: p.onPrimary.withValues(alpha: 0.25),
          ),
        ),
      ]),
    );
  }
}
