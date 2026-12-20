import 'dart:convert';

import 'package:flutter/material.dart';
import '../ui/glass.dart';
import '../ui/mishkat_ui.dart';
import 'package:flutter/services.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:share_plus/share_plus.dart';
import '../publish/text_card.dart';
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
        count: ((x['count'] as num?)?.toInt() ?? 1) < 1 ? 1 : ((x['count'] as num?)?.toInt() ?? 1),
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
        appBar: AppBar(title: const Text('الأذكار'), backgroundColor: Colors.transparent, scrolledUnderElevation: 0, flexibleSpace: const GlassBarBackground()),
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
              Container(
                key: const ValueKey('adhkar-review-note'),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: pal.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: pal.outline)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Icon(Icons.info_outline, size: 18, color: pal.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('الأذكار قيد المراجعة الشرعية. ما تمّ تدقيقه يحمل علامة «موثّق»، والباقي يُعرض بمصدره ودرجته كما وردا في المصدر.',
                        style: tt.bodySmall?.copyWith(color: pal.textSecondary, height: 1.6)),
                  ),
                ]),
              ),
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
        for (var i = 0; i < widget.chapter.items.length; i++) _card(context, widget.chapter.items[i], fav, i),
      ]),
    );
  }

  Widget _card(BuildContext context, Dhikr d, Set<String> fav, int index) {
    final p = context.mishkat.palette;
    final spec = context.mishkat;
    final tt = Theme.of(context).textTheme;
    final cur = widget.store.progress(d.id);
    final done = cur >= d.count;
    final quranic = d.grade == 'قرآن';
    final shape = spec.isBase
        ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: BorderSide(color: done ? p.primary : p.outline, width: done ? 1.6 : 1))
        : mishkatSurfaceShape(spec.button, borderColor: done ? p.primary : p.outline, borderWidth: done ? 1.6 : 1);
    return FadeSlideIn(
      index: index,
      child: Padding(
        key: ValueKey('dhikr-${d.id}'),
        padding: const EdgeInsets.only(bottom: 14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          decoration: ShapeDecoration(shape: shape, color: done ? Color.alphaBlend(p.primary.withValues(alpha: 0.07), p.surface) : p.surface),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
            Row(children: <Widget>[
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: ShapeDecoration(shape: spec.isBase ? const CircleBorder() : mishkatIconBadgeShape(spec.button), color: p.primary.withValues(alpha: 0.12)),
                child: Text('${index + 1}', style: tt.labelMedium?.copyWith(color: p.primary, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              if (quranic) const StatusChip('قرآن كريم — نص تنزيل', icon: Icons.verified, tone: ChipTone.good),
              if (d.reviewedBy.isNotEmpty) StatusChip('مراجعة بشرية: ${d.reviewedBy}', key: ValueKey('reviewed-${d.id}'), icon: Icons.how_to_reg, tone: ChipTone.good),
              if (d.autoMatched)
                const Flexible(child: StatusChip('مطابقة آلية — قيد التدقيق البشري', key: null, icon: Icons.hourglass_top, tone: ChipTone.warn)),
            ]),
            if (d.autoMatched) SizedBox(height: 0, width: 0, key: ValueKey('auto-${d.id}')),
            const SizedBox(height: 14),
            Text(d.text, textAlign: TextAlign.start, style: tt.titleLarge?.copyWith(fontSize: 23, height: 2.0, fontWeight: FontWeight.w500, color: p.textPrimary)),
            const SizedBox(height: 12),
            SourceBox(key: ValueKey('src-${d.id}'), d: d),
            const SizedBox(height: 14),
            Row(children: <Widget>[
              _CounterRing(
                key: ValueKey('tap-${d.id}'),
                countKey: ValueKey('count-${d.id}'),
                value: cur,
                total: d.count,
                onTap: () async {
                  await widget.store.tap(d.id, d.count);
                  HapticFeedback.selectionClick();
                  setState(() {});
                },
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Wrap(alignment: WrapAlignment.end, children: <Widget>[
              _action(Icons.copy_outlined, 'نسخ', ValueKey('copy-${d.id}'), () {
                Clipboard.setData(ClipboardData(text: '${d.text}\n\nالمصدر: ${d.source}'));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
              }),
              _action(Icons.refresh, 'إعادة', ValueKey('reset-${d.id}'), () async {
                await widget.store.reset(d.id);
                setState(() {});
              }),
              if (widget.config?.buttonVisible('adhkar.share') ?? true)
                _action(Icons.ios_share, 'مشاركة', ValueKey('share-${d.id}'), () => widget.shareText('${d.text}\n\nالمصدر: ${d.source}')),
              if (widget.config?.buttonVisible('adhkar.share') ?? true)
                _action(Icons.image_outlined, 'بطاقة', ValueKey('card-${d.id}'),
                    () => showTextCardSheet(context, lines: <String>[d.text], attribution: 'المصدر: ${d.source}', fileName: 'dhikr-${d.id}.png')),
              if (widget.config?.buttonVisible('adhkar.favorite') ?? true)
                _action(fav.contains(d.id) ? Icons.favorite : Icons.favorite_border, 'مفضلة', ValueKey('favd-${d.id}'), () async {
                  await widget.store.toggleFavorite(d.id);
                  setState(() {});
                }, active: fav.contains(d.id)),
                ]),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _action(IconData i, String tip, Key k, VoidCallback f, {bool active = false}) {
    final p = context.mishkat.palette;
    return IconButton(key: k, tooltip: tip, onPressed: f, icon: Icon(i, color: active ? p.primary : p.textSecondary));
  }
}

/// Large circular counter: the ring fills as the dhikr is repeated; tapping pulses it.
class _CounterRing extends StatefulWidget {
  const _CounterRing({super.key, required this.countKey, required this.value, required this.total, required this.onTap});
  final Key countKey;
  final int value;
  final int total;
  final VoidCallback onTap;

  @override
  State<_CounterRing> createState() => _CounterRingState();
}

class _CounterRingState extends State<_CounterRing> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final done = widget.value >= widget.total;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.93 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        child: SizedBox(
          width: 92,
          height: 92,
          child: Stack(alignment: Alignment.center, children: <Widget>[
            SizedBox(
              width: 92,
              height: 92,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: widget.total == 0 ? 0 : (widget.value / widget.total).clamp(0, 1).toDouble()),
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => CircularProgressIndicator(value: v, strokeWidth: 7, strokeCap: StrokeCap.round, color: p.primary, backgroundColor: p.outline),
              ),
            ),
            Container(
              width: 70,
              height: 70,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: <Color>[p.primary, p.primaryEnd]),
                boxShadow: <BoxShadow>[BoxShadow(color: p.primary.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 5))],
              ),
              child: done
                  ? Icon(Icons.check_rounded, color: p.onPrimary, size: 32)
                  : Text('${widget.value} / ${widget.total}', key: widget.countKey, style: tt.titleSmall?.copyWith(color: p.onPrimary, fontWeight: FontWeight.w700)),
            ),
            if (done) Positioned(bottom: -2, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6), color: p.surface, child: Text('${widget.value} / ${widget.total}', key: widget.countKey, style: tt.labelSmall?.copyWith(color: p.primary, fontWeight: FontWeight.w700)))),
          ]),
        ),
      ),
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
    return Padding(
      key: const ValueKey('chapter-progress'),
      padding: const EdgeInsets.only(bottom: 14),
      child: HeroPanel(
        child: Row(children: <Widget>[
          SizedBox(
            width: 76,
            height: 76,
            child: Stack(alignment: Alignment.center, children: <Widget>[
              SizedBox(
                width: 76,
                height: 76,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: total == 0 ? 0 : done / total),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => CircularProgressIndicator(value: v, strokeWidth: 7, strokeCap: StrokeCap.round, color: p.onPrimary, backgroundColor: p.onPrimary.withValues(alpha: 0.25)),
                ),
              ),
              Text('$done/$total', style: tt.titleMedium?.copyWith(color: p.onPrimary, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
              Text('تقدّم اليوم: $done من $total', style: tt.titleMedium?.copyWith(color: p.onPrimary, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(done == total && total > 0 ? 'أتممت هذا الباب، تقبّل الله منك' : 'اضغط على الدائرة لعدّ كل ذكر',
                  style: tt.bodySmall?.copyWith(color: p.onPrimary.withValues(alpha: 0.88))),
            ]),
          ),
        ]),
      ),
    );
  }
}


/// Source / takhrij shown as a tidy, collapsible block so it never competes with the dhikr text.
class SourceBox extends StatefulWidget {
  const SourceBox({super.key, required this.d});
  final Dhikr d;
  @override
  State<SourceBox> createState() => SourceBoxState();
}

class SourceBoxState extends State<SourceBox> {
  bool _open = false;

  Widget _row(BuildContext context, String label, String value) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final latin = RegExp(r'[A-Za-z]').hasMatch(value);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
        SizedBox(width: 62, child: Text(label, style: tt.labelMedium?.copyWith(color: p.textSecondary, fontWeight: FontWeight.w700))),
        Expanded(
          child: Directionality(
            textDirection: latin ? TextDirection.ltr : TextDirection.rtl,
            child: Text(value, textAlign: TextAlign.start, style: tt.bodySmall?.copyWith(color: p.textPrimary.withValues(alpha: 0.82), height: 1.7)),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final d = widget.d;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(14), border: Border.all(color: p.outline.withValues(alpha: 0.6))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
        InkWell(
          key: ValueKey('src-toggle-${d.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(children: <Widget>[
              Icon(Icons.menu_book_outlined, size: 18, color: p.primary),
              const SizedBox(width: 8),
              Text('المصدر والتخريج', style: tt.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
              const Spacer(),
              if (d.grade.isNotEmpty && d.grade.length <= 14) StatusChip(d.grade, tone: d.grade == 'قرآن' ? ChipTone.good : ChipTone.neutral),
              const SizedBox(width: 6),
              AnimatedRotation(turns: _open ? 0.5 : 0, duration: const Duration(milliseconds: 200), child: Icon(Icons.expand_more, color: p.textSecondary)),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
                    Divider(height: 1, color: p.outline),
                    _row(context, 'المصدر', d.source),
                    if (d.takhrij.isNotEmpty) _row(context, 'التخريج', d.takhrij),
                    if (d.grade.isNotEmpty) _row(context, 'الدرجة', d.grade),
                  ]),
                )
              : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}
