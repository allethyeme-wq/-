import 'package:flutter/material.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_loader.dart';
import 'hifz_store.dart';

/// Memorisation (الحفظ): practise ayat with progressive hiding, mark them learned, and review them on a
/// spaced schedule. Text comes unmodified from the bundled Tanzil data.
class HifzPage extends StatefulWidget {
  const HifzPage({super.key, required this.prefs, required this.config, this.loader, this.now});
  final SharedPreferences prefs;
  final RemoteConfig config;
  final Future<QuranData> Function()? loader;
  final DateTime Function()? now;

  @override
  State<HifzPage> createState() => _HifzPageState();
}

class _HifzPageState extends State<HifzPage> {
  late final Future<QuranData> _f = (widget.loader ?? () async => (await loadQuranAssets()).$1)();
  late final HifzStore _store = HifzStore(widget.prefs, now: widget.now);
  int _sura = 112;
  int _from = 1;
  int _to = 4;

  @override
  Widget build(BuildContext context) {
    if (!widget.config.featureEnabled('memorization')) {
      return Scaffold(
          appBar: AppBar(title: const Text('الحفظ')),
          body: const Center(key: ValueKey('hifz-off'), child: Text('هذه الميزة غير متاحة حالياً')));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('الحفظ')),
      body: FutureBuilder<QuranData>(
        future: _f,
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text('تعذّر تحميل المصحف'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return _body(context, snap.data!);
        },
      ),
    );
  }

  Widget _body(BuildContext context, QuranData data) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final due = _store.due();
    final sura = data.suras.firstWhere((s) => s.index == _sura);
    if (_to > sura.ayas) _to = sura.ayas;
    if (_from > _to) _from = _to;
    return ListView(padding: const EdgeInsets.all(16), children: <Widget>[
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: <Color>[p.primary, p.primaryEnd]),
        ),
        child: Row(children: <Widget>[
          Expanded(child: _stat(context, '${_store.learnedCount}', 'آية محفوظة', 'hifz-learned')),
          Container(width: 1, height: 44, color: p.onPrimary.withValues(alpha: 0.3)),
          Expanded(child: _stat(context, '${due.length}', 'مراجعة اليوم', 'hifz-due')),
        ]),
      ),
      const SizedBox(height: 14),
      if (due.isNotEmpty)
        FilledButton.icon(
          key: const ValueKey('hifz-review'),
          icon: const Icon(Icons.replay),
          label: Text('ابدأ مراجعة اليوم (${due.length})'),
          onPressed: () => _open(data, due, review: true),
        ),
      const SizedBox(height: 18),
      Text('حفظ جديد', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      DropdownButtonFormField<int>(
        key: const ValueKey('hifz-sura'),
        initialValue: _sura,
        decoration: const InputDecoration(labelText: 'السورة', border: OutlineInputBorder()),
        items: <DropdownMenuItem<int>>[
          for (final s in data.suras) DropdownMenuItem<int>(value: s.index, child: Text('${s.index}. ${s.name}')),
        ],
        onChanged: (v) => setState(() {
          _sura = v!;
          _from = 1;
          _to = data.suras.firstWhere((s) => s.index == _sura).ayas.clamp(1, 5);
        }),
      ),
      const SizedBox(height: 12),
      Row(children: <Widget>[
        Expanded(child: _numPicker('من آية', _from, 1, _to, (v) => setState(() => _from = v), 'hifz-from')),
        const SizedBox(width: 12),
        Expanded(child: _numPicker('إلى آية', _to, _from, sura.ayas, (v) => setState(() => _to = v), 'hifz-to')),
      ]),
      const SizedBox(height: 6),
      Text('محفوظ من هذه السورة: ${_store.learnedInSura(_sura)} من ${sura.ayas}',
          key: const ValueKey('hifz-sura-progress'), style: tt.bodySmall?.copyWith(color: p.textSecondary)),
      const SizedBox(height: 12),
      FilledButton(
        key: const ValueKey('hifz-start'),
        onPressed: () => _open(data, <int>[for (var a = _from; a <= _to; a++) _sura * 1000 + a], review: false),
        child: const Text('ابدأ التدريب'),
      ),
    ]);
  }

  Widget _stat(BuildContext context, String v, String label, String key) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    return Column(children: <Widget>[
      Text(v, key: ValueKey(key), style: tt.headlineMedium?.copyWith(color: p.onPrimary, fontWeight: FontWeight.w700)),
      Text(label, style: tt.bodySmall?.copyWith(color: p.onPrimary.withValues(alpha: 0.9))),
    ]);
  }

  Widget _numPicker(String label, int v, int min, int max, ValueChanged<int> on, String key) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      child: Row(children: <Widget>[
        IconButton(key: ValueKey('$key-minus'), icon: const Icon(Icons.remove), onPressed: v > min ? () => on(v - 1) : null),
        Expanded(child: Text('$v', key: ValueKey(key), textAlign: TextAlign.center)),
        IconButton(key: ValueKey('$key-plus'), icon: const Icon(Icons.add), onPressed: v < max ? () => on(v + 1) : null),
      ]),
    );
  }

  Future<void> _open(QuranData data, List<int> keys, {required bool review}) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _Session(data: data, store: _store, keys: keys, review: review)),
    ));
    if (mounted) setState(() {});
  }
}

class _Session extends StatefulWidget {
  const _Session({required this.data, required this.store, required this.keys, required this.review});
  final QuranData data;
  final HifzStore store;
  final List<int> keys;
  final bool review;

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  int _i = 0;
  HideLevel _level = HideLevel.alternate;
  final Set<int> _revealed = <int>{};
  bool _all = false;

  Ayah get _ayah => widget.data.ayah(widget.keys[_i] ~/ 1000, widget.keys[_i] % 1000)!;

  void _next() {
    if (_i + 1 >= widget.keys.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _i++;
      _revealed.clear();
      _all = false;
      if (widget.review) _level = HideLevel.all;
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.review) _level = HideLevel.all;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final a = _ayah;
    final words = a.text.trim().split(RegExp(r'\s+'));
    final mask = hiddenMask(a.text, _level);
    final sura = widget.data.suras.firstWhere((s) => s.index == a.sura);
    return Scaffold(
      appBar: AppBar(title: Text('${sura.name} · الآية ${a.aya}', key: const ValueKey('hifz-title'))),
      body: ListView(padding: const EdgeInsets.all(18), children: <Widget>[
        Text('${_i + 1} / ${widget.keys.length}', key: const ValueKey('hifz-progress'), style: tt.bodySmall?.copyWith(color: p.textSecondary)),
        const SizedBox(height: 10),
        if (!widget.review)
          Wrap(spacing: 8, children: <Widget>[
            for (final e in <(HideLevel, String)>[
              (HideLevel.none, 'كاملة'),
              (HideLevel.alternate, 'كلمة وكلمة'),
              (HideLevel.lastHalf, 'النصف الأخير'),
              (HideLevel.all, 'مخفية'),
            ])
              ChoiceChip(
                key: ValueKey('level-${e.$1.name}'),
                label: Text(e.$2),
                selected: _level == e.$1,
                onSelected: (_) => setState(() {
                  _level = e.$1;
                  _revealed.clear();
                  _all = false;
                }),
              ),
          ]),
        const SizedBox(height: 16),
        Container(
          key: const ValueKey('hifz-card'),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: p.outline)),
          child: Wrap(spacing: 8, runSpacing: 12, textDirection: TextDirection.rtl, children: <Widget>[
            for (var w = 0; w < words.length; w++)
              if (mask[w] && !_all && !_revealed.contains(w))
                GestureDetector(
                  key: ValueKey('hidden-$w'),
                  onTap: () => setState(() => _revealed.add(w)),
                  child: Container(
                    width: 14.0 * (words[w].length.clamp(2, 9)),
                    height: 34,
                    decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  ),
                )
              else
                Text(words[w], key: ValueKey('word-$w'), style: const TextStyle(fontFamily: 'KFGQPCHafs', fontSize: 30, height: 1.6)),
          ]),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const ValueKey('hifz-reveal'),
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('أظهر الآية'),
          onPressed: () => setState(() => _all = true),
        ),
        const SizedBox(height: 10),
        Row(children: <Widget>[
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('hifz-again'),
              onPressed: () async {
                if (widget.review) await widget.store.review(widget.keys[_i], remembered: false);
                _next();
              },
              child: Text(widget.review ? 'نسيتها' : 'التالية'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              key: const ValueKey('hifz-done'),
              onPressed: () async {
                if (widget.review) {
                  await widget.store.review(widget.keys[_i], remembered: true);
                } else {
                  await widget.store.markLearned(widget.keys[_i]);
                }
                _next();
              },
              child: Text(widget.review ? 'تذكّرتها' : 'حفظتها'),
            ),
          ),
        ]),
      ]),
    );
  }
}
