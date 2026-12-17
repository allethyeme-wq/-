import 'dart:math';

import 'package:flutter/material.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_loader.dart';
import '../ui/mishkat_ui.dart';
import 'hifz_plan.dart';
import 'hifz_quiz.dart';
import 'hifz_reminder.dart';
import 'hifz_store.dart';

/// Memorisation (الحفظ): practise ayat with progressive hiding, mark them learned, and review them on a
/// spaced schedule. Text comes unmodified from the bundled Tanzil data.
class HifzPage extends StatefulWidget {
  const HifzPage({super.key, required this.prefs, required this.config, this.loader, this.now, this.reminder});
  final HifzReminderScheduler? reminder;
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
  late final HifzPlanStore _plans = HifzPlanStore(widget.prefs, _store);
  late final HifzReminderScheduler _reminder = widget.reminder ?? LocalHifzReminder();
  late HifzReminderSettings _rem = HifzReminderSettings.load(widget.prefs);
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
      const SizedBox(height: 14),
      _planCard(context, data),
      const SizedBox(height: 14),
      _logCard(context),
      const SizedBox(height: 14),
      _reminderCard(context),
      const SizedBox(height: 14),
      OutlinedButton.icon(
        key: const ValueKey('hifz-quiz'),
        icon: const Icon(Icons.quiz_outlined),
        label: const Text('اختبار تسميع: أكمل الكلمة'),
        onPressed: _store.learnedCount == 0 ? null : () => _openQuiz(data),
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

  Widget _card(BuildContext context, List<Widget> children) {
    final p = context.mishkat.palette;
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.outline)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }

  Widget _planCard(BuildContext context, QuranData data) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final plan = _plans.plan;
    if (plan == null) {
      return _card(context, <Widget>[
        Text('خطة الحفظ', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text('اختر سورة وعدد الآيات يومياً، ويحسب التطبيق وردك اليومي والأسبوعي.', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
        const SizedBox(height: 10),
        FilledButton(key: const ValueKey('plan-create'), onPressed: () => _editPlan(data), child: const Text('إنشاء خطة')),
      ]);
    }
    final sura = data.suras.firstWhere((x) => x.index == plan.sura);
    final left = _plans.remaining(sura.ayas).length;
    final portion = _plans.todayPortion(sura.ayas);
    final done = sura.ayas - left;
    return _card(context, <Widget>[
      Row(children: <Widget>[
        Expanded(child: Text('خطتي: سورة ${sura.name}', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        IconButton(key: const ValueKey('plan-edit'), icon: const Icon(Icons.edit_outlined), onPressed: () => _editPlan(data)),
      ]),
      Text('${plan.perDay} آيات يومياً · الهدف الأسبوعي ${plan.weeklyTarget}', key: const ValueKey('plan-target'), style: tt.bodySmall?.copyWith(color: p.textSecondary)),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(key: const ValueKey('plan-progress'), value: done / sura.ayas, minHeight: 10),
      ),
      const SizedBox(height: 6),
      Text(left == 0 ? 'أتممت حفظ السورة' : 'محفوظ $done من ${sura.ayas} · يتبقى ${_plans.daysToFinish(sura.ayas)} يوماً بهذه الوتيرة',
          key: const ValueKey('plan-status'), style: tt.bodySmall),
      const SizedBox(height: 10),
      if (portion.isNotEmpty)
        FilledButton.icon(
          key: const ValueKey('plan-today'),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text('ورد اليوم (${portion.length} آيات)'),
          onPressed: () => _open(data, portion, review: false),
        )
      else if (left > 0)
        Text('أنجزت ورد اليوم', key: const ValueKey('plan-done-today'), style: tt.bodyMedium?.copyWith(color: p.primary, fontWeight: FontWeight.w700)),
    ]);
  }

  Future<void> _editPlan(QuranData data) async {
    var sura = _plans.plan?.sura ?? _sura;
    var per = _plans.plan?.perDay ?? 3;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, set) => Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
              DropdownButtonFormField<int>(
                key: const ValueKey('plan-sura'),
                initialValue: sura,
                decoration: const InputDecoration(labelText: 'السورة', border: OutlineInputBorder()),
                items: <DropdownMenuItem<int>>[
                  for (final x in data.suras) DropdownMenuItem<int>(value: x.index, child: Text('${x.index}. ${x.name}')),
                ],
                onChanged: (v) => set(() => sura = v!),
              ),
              const SizedBox(height: 12),
              _numPicker('آيات يومياً', per, 1, 30, (v) => set(() => per = v), 'plan-per'),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('plan-save'),
                onPressed: () async {
                  await _plans.setPlan(sura, per);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('حفظ الخطة'),
              ),
              if (_plans.plan != null)
                TextButton(
                  key: const ValueKey('plan-clear'),
                  onPressed: () async {
                    await _plans.clear();
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: const Text('حذف الخطة'),
                ),
            ]),
          ),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _logCard(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final days = _store.lastDays(7);
    final maxV = days.fold<int>(1, (m, d) => d.learned + d.reviewed > m ? d.learned + d.reviewed : m);
    final weekLearned = days.fold<int>(0, (a, d) => a + d.learned);
    final weekReviewed = days.fold<int>(0, (a, d) => a + d.reviewed);
    final q = days.fold<int>(0, (a, d) => a + d.quizQuestions);
    final c = days.fold<int>(0, (a, d) => a + d.quizCorrect);
    return _card(context, <Widget>[
      Row(children: <Widget>[
        Expanded(child: Text('سجل الإنجاز', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        Text('${_store.streak()} يوم متتالي', key: const ValueKey('hifz-streak'), style: tt.bodyMedium?.copyWith(color: p.primary, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 12),
      SizedBox(
        height: 70,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: <Widget>[
          for (final d in days)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Container(
                  key: ValueKey('bar-${d.day - _store.today}'),
                  height: 6 + 60.0 * (d.learned + d.reviewed) / maxV,
                  decoration: BoxDecoration(
                    color: (d.learned + d.reviewed) == 0 ? p.outline : p.primary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Text('هذا الأسبوع: حفظ $weekLearned · مراجعة $weekReviewed${q > 0 ? ' · اختبارات $c/$q' : ''}',
          key: const ValueKey('hifz-week'), style: tt.bodySmall?.copyWith(color: p.textSecondary)),
    ]);
  }

  Widget _reminderCard(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.mishkat.palette;
    String two(int v) => v.toString().padLeft(2, '0');
    return _card(context, <Widget>[
      SwitchListTile(
        key: const ValueKey('hifz-reminder-switch'),
        contentPadding: EdgeInsets.zero,
        title: Text('تذكير يومي بالحفظ', style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text(_remNote ?? 'إشعار محلي على جهازك في الوقت الذي تختاره', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
        value: _rem.on,
        onChanged: _setReminder,
      ),
      if (_rem.on)
        OutlinedButton.icon(
          key: const ValueKey('hifz-reminder-time'),
          icon: const Icon(Icons.schedule),
          label: Text('${two(_rem.hour)}:${two(_rem.minute)}'),
          onPressed: _pickTime,
        ),
    ]);
  }

  String? _remNote;

  Future<void> _setReminder(bool on) async {
    if (on && !await _reminder.requestPermission()) {
      setState(() => _remNote = 'إذن الإشعارات غير ممنوح');
      return;
    }
    _rem = HifzReminderSettings(on: on, hour: _rem.hour, minute: _rem.minute);
    await _rem.save(widget.prefs);
    await _syncReminder();
    if (mounted) setState(() => _remNote = null);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: _rem.hour, minute: _rem.minute));
    if (t == null) return;
    _rem = HifzReminderSettings(on: true, hour: t.hour, minute: t.minute);
    await _rem.save(widget.prefs);
    await _syncReminder();
    if (mounted) setState(() {});
  }

  Future<void> _syncReminder() async {
    if (!_rem.on) {
      await _reminder.cancel();
      return;
    }
    final now = (widget.now ?? DateTime.now)();
    await _reminder.schedule(reminderMoments(now, _rem.hour, _rem.minute), 'وقت الحفظ', 'ورد اليوم ومراجعتك في انتظارك');
  }

  Future<void> _openQuiz(QuranData data) async {
    final learned = _store.due().isNotEmpty ? _store.due() : _learnedKeys();
    final pick = (learned..shuffle(Random(_store.today))).take(5).toList();
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: _QuizPage(data: data, store: _store, keys: pick)),
    ));
    if (mounted) setState(() {});
  }

  List<int> _learnedKeys() => <int>[
        for (var i = 1; i <= 114; i++) ..._store.learnedKeysInSura(i),
      ];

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
    final spec = context.mishkat;
    final total = widget.keys.length;
    return Scaffold(
      appBar: AppBar(title: Text('${sura.name} · الآية ${a.aya}', key: const ValueKey('hifz-title'))),
      body: Column(children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
          child: Row(children: <Widget>[
            Text('${_i + 1} / $total', key: const ValueKey('hifz-progress'), style: tt.labelLarge?.copyWith(color: p.textSecondary, fontWeight: FontWeight.w700)),
            const SizedBox(width: 12),
            Expanded(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: (_i + 1) / total),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: v, minHeight: 6)),
              ),
            ),
            const SizedBox(width: 10),
            StatusChip(widget.review ? 'مراجعة' : 'حفظ جديد', icon: widget.review ? Icons.replay : Icons.bookmark_add_outlined, tone: ChipTone.good),
          ]),
        ),
        if (!widget.review)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(18), border: Border.all(color: p.outline)),
              child: Row(children: <Widget>[
                for (final e in <(HideLevel, String, IconData)>[
                  (HideLevel.none, 'كاملة', Icons.visibility_outlined),
                  (HideLevel.alternate, 'كلمة وكلمة', Icons.view_agenda_outlined),
                  (HideLevel.lastHalf, 'النصف الأخير', Icons.vertical_split),
                  (HideLevel.all, 'مخفية', Icons.visibility_off_outlined),
                ])
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: _level == e.$1,
                      label: e.$2,
                      child: InkWell(
                        key: ValueKey('level-${e.$1.name}'),
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() {
                          _level = e.$1;
                          _revealed.clear();
                          _all = false;
                        }),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                          decoration: BoxDecoration(color: _level == e.$1 ? p.primary : Colors.transparent, borderRadius: BorderRadius.circular(14)),
                          child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                            Icon(e.$3, size: 18, color: _level == e.$1 ? p.onPrimary : p.textSecondary),
                            const SizedBox(height: 2),
                            Text(e.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _level == e.$1 ? p.onPrimary : p.textSecondary)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 26),
              child: Center(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[
            Container(
              key: const ValueKey('hifz-card'),
              decoration: ShapeDecoration(
                shape: spec.isBase
                    ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: BorderSide(color: p.outline))
                    : mishkatSurfaceShape(spec.button, borderColor: p.outline),
                color: p.surface,
                shadows: <BoxShadow>[BoxShadow(color: p.primary.withValues(alpha: 0.10), blurRadius: 26, offset: const Offset(0, 12))],
              ),
              child: ClipPath(
                clipper: ShapeBorderClipper(
                    shape: spec.isBase ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)) : mishkatSurfaceShape(spec.button)),
                child: CustomPaint(
                  foregroundPainter: MishkatMotion.of(context).decorative ? OrnamentPainter(spec.ornament, p.primary.withValues(alpha: 0.07)) : null,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 26, 20, 26).copyWith(top: 0, bottom: 0),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: max(220, (box.maxHeight - 26) * 0.7)),
                      child: Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 26), child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      layoutBuilder: (cur, prev) => Stack(alignment: Alignment.center, children: <Widget>[...prev, if (cur != null) cur]),
                      transitionBuilder: (c, anim) => FadeTransition(
                          opacity: anim, child: SlideTransition(position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero).animate(anim), child: c)),
                      child: Wrap(
                        key: ValueKey<String>('$_i-${_level.name}'),
                        alignment: WrapAlignment.center,
                        spacing: 9,
                        runSpacing: 14,
                        textDirection: TextDirection.rtl,
                        children: <Widget>[
                          for (var w = 0; w < words.length; w++)
                            if (mask[w] && !_all && !_revealed.contains(w))
                              GestureDetector(
                                key: ValueKey('hidden-$w'),
                                onTap: () => setState(() => _revealed.add(w)),
                                child: Container(
                                  width: 15.0 * (words[w].length.clamp(2, 9)),
                                  height: 38,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: p.primary.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: p.primary.withValues(alpha: 0.35)),
                                  ),
                                  child: Icon(Icons.touch_app_outlined, size: 15, color: p.primary.withValues(alpha: 0.6)),
                                ),
                              )
                            else
                              Text(words[w], key: ValueKey('word-$w'), style: TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 31, height: 1.7, color: p.textPrimary)),
                        ],
                      ),
                    )))),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text('المس الكلمة المخفية لإظهارها', textAlign: TextAlign.center, style: tt.bodySmall?.copyWith(color: p.textSecondary)),
              ])),
            ),
          )),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
              TextButton.icon(
                key: const ValueKey('hifz-reveal'),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('أظهر الآية'),
                onPressed: () => setState(() => _all = true),
              ),
              Row(children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('hifz-again'),
                    icon: Icon(widget.review ? Icons.close_rounded : Icons.skip_previous_rounded),
                    onPressed: () async {
                      if (widget.review) await widget.store.review(widget.keys[_i], remembered: false);
                      _next();
                    },
                    label: Text(widget.review ? 'نسيتها' : 'التالية'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    key: const ValueKey('hifz-done'),
                    icon: const Icon(Icons.check_rounded),
                    onPressed: () async {
                      if (widget.review) {
                        await widget.store.review(widget.keys[_i], remembered: true);
                      } else {
                        await widget.store.markLearned(widget.keys[_i]);
                      }
                      _next();
                    },
                    label: Text(widget.review ? 'تذكّرتها' : 'حفظتها'),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _QuizPage extends StatefulWidget {
  const _QuizPage({required this.data, required this.store, required this.keys});
  final QuranData data;
  final HifzStore store;
  final List<int> keys;

  @override
  State<_QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<_QuizPage> {
  late final List<(int, RecitationQuestion)> _qs = _build();
  int _i = 0;
  int _correct = 0;
  int? _picked;

  List<(int, RecitationQuestion)> _build() {
    final out = <(int, RecitationQuestion)>[];
    for (final k in widget.keys) {
      final a = widget.data.ayah(k ~/ 1000, k % 1000);
      if (a == null) continue;
      final suraWords = <String>[
        for (final x in widget.data.ayatOfSura(a.sura)) ...x.text.trim().split(RegExp(r'\s+')),
      ];
      final q = buildRecitationQuestion(a.text, suraWords, k * 31 + widget.store.today);
      if (q != null) out.add((k, q));
    }
    return out;
  }

  Future<void> _finish() async {
    await widget.store.recordQuiz(questions: _qs.length, correct: _correct);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    if (_qs.isEmpty) {
      return Scaffold(appBar: AppBar(title: const Text('اختبار التسميع')), body: const Center(child: Text('احفظ بعض الآيات أولاً')));
    }
    if (_i >= _qs.length) {
      return Scaffold(
        appBar: AppBar(title: const Text('اختبار التسميع')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            Text('$_correct / ${_qs.length}', key: const ValueKey('quiz-score'), style: tt.displayMedium?.copyWith(color: p.primary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            FilledButton(key: const ValueKey('quiz-close'), onPressed: () => Navigator.of(context).pop(), child: const Text('إغلاق')),
          ]),
        ),
      );
    }
    final (key, q) = _qs[_i];
    final sura = widget.data.suras.firstWhere((s) => s.index == key ~/ 1000);
    return Scaffold(
      appBar: AppBar(title: Text('${sura.name} · الآية ${key % 1000}')),
      body: ListView(padding: const EdgeInsets.all(18), children: <Widget>[
        Text('${_i + 1} / ${_qs.length}', key: const ValueKey('quiz-progress'), style: tt.bodySmall?.copyWith(color: p.textSecondary)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: p.outline)),
          child: Text('${q.shown.join(' ')} …', key: const ValueKey('quiz-prompt'), style: const TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 30, height: 1.6)),
        ),
        const SizedBox(height: 16),
        Text('ما الكلمة التالية؟', style: tt.titleMedium),
        const SizedBox(height: 8),
        for (var o = 0; o < q.options.length; o++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              key: ValueKey('opt-$o'),
              style: _picked == null
                  ? null
                  : OutlinedButton.styleFrom(
                      backgroundColor: o == q.correctIndex
                          ? Colors.green.withValues(alpha: 0.18)
                          : (o == _picked ? Colors.red.withValues(alpha: 0.15) : null)),
              onPressed: _picked != null
                  ? null
                  : () => setState(() {
                        _picked = o;
                        if (o == q.correctIndex) _correct++;
                      }),
              child: Text(q.options[o], style: const TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 26)),
            ),
          ),
        if (_picked != null)
          FilledButton(
            key: const ValueKey('quiz-next'),
            onPressed: () async {
              if (_i + 1 >= _qs.length) await _finish();
              setState(() {
                _i++;
                _picked = null;
              });
            },
            child: Text(_i + 1 >= _qs.length ? 'النتيجة' : 'التالي'),
          ),
      ]),
    );
  }
}
