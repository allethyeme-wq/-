import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../names/names_page.dart';
import 'learn_store.dart';
import 'quiz_engine.dart';

class LearnPage extends StatefulWidget {
  const LearnPage({super.key, required this.prefs, required this.config, this.loader, this.seed, this.now});
  final SharedPreferences prefs;
  final RemoteConfig config;
  final Future<NamesBundle> Function()? loader;
  final int? seed;
  final DateTime Function()? now;
  @override
  State<LearnPage> createState() => _LearnPageState();
}

class _LearnPageState extends State<LearnPage> {
  late final Future<NamesBundle> _b = (widget.loader ?? loadNamesBundle)();
  late final LearnStore _store = LearnStore(widget.prefs, now: widget.now);
  LearnLevel _level = LearnLevel.medium;

  Future<void> _start(NamesBundle b, LearnTopic t) async {
    final qs = QuizEngine(b.data, b.names, seed: widget.seed).build(t, 10, level: _level);
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => Directionality(textDirection: TextDirection.rtl, child: QuizPage(topic: t, questions: qs, store: _store))));
    if (mounted) setState(() {});
  }

  Future<void> _daily(NamesBundle b) async {
    final qs = QuizEngine(b.data, b.names, seed: _store.dailySeed).build(LearnTopic.mixed, 10);
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(
        builder: (_) => Directionality(
            textDirection: TextDirection.rtl, child: QuizPage(topic: LearnTopic.mixed, questions: qs, store: _store, daily: true))));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.config.featureEnabled('quizzes')) {
      return Scaffold(appBar: AppBar(title: const Text('التعلّم')), body: const Center(key: Key('learn-off'), child: Text('هذه الميزة غير متاحة حالياً')));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('التعلّم')),
      body: FutureBuilder<NamesBundle>(
        future: _b,
        builder: (c, s) {
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final b = s.data!;
          final acc = _store.answered == 0 ? 0 : (_store.correct * 100 / _store.answered).round();
          return ListView(padding: const EdgeInsets.all(16), children: <Widget>[
            Card(
              key: const Key('learn-stats'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: <Widget>[
                  _Stat('${_store.streak}', 'أيام متتالية', Icons.local_fire_department),
                  _Stat('${_store.answered}', 'سؤالاً أُجيب', Icons.quiz),
                  _Stat('$acc%', 'الدقة', Icons.track_changes),
                  _Stat('${_store.level}', 'المستوى', Icons.military_tech),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                Text('نقاط الخبرة: ${_store.xpIntoLevel} / 300', key: const Key('learn-xp'), style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(value: _store.xpIntoLevel / 300, minHeight: 8),
                ),
              ]),
            ),
            _LearnTile(
              tileKey: const Key('daily-challenge'),
              icon: _store.dailyDone ? Icons.check_circle : Icons.bolt,
              title: 'تحدي اليوم',
              subtitle: Text(_store.dailyDone ? 'أُنجز اليوم: ${_store.dailyScore} / 10' : '10 أسئلة جديدة كل يوم · +50 نقطة'),
              onTap: _store.dailyDone ? () {} : () => _daily(b),
            ),
            const SizedBox(height: 8),
            SegmentedButton<LearnLevel>(
              key: const Key('level-picker'),
              segments: const <ButtonSegment<LearnLevel>>[
                ButtonSegment<LearnLevel>(value: LearnLevel.easy, label: Text('سهل'), icon: Icon(Icons.sentiment_satisfied_alt)),
                ButtonSegment<LearnLevel>(value: LearnLevel.medium, label: Text('متوسط'), icon: Icon(Icons.trending_up)),
                ButtonSegment<LearnLevel>(value: LearnLevel.hard, label: Text('صعب'), icon: Icon(Icons.local_fire_department)),
              ],
              selected: <LearnLevel>{_level},
              onSelectionChanged: (v) => setState(() => _level = v.first),
            ),
            const SizedBox(height: 12),
            for (final t in LearnTopic.values)
              _LearnTile(
                tileKey: Key('topic-${t.name}'),
                icon: t == LearnTopic.quran ? Icons.menu_book : t == LearnTopic.names ? Icons.auto_awesome : Icons.shuffle,
                title: learnTopicTitle(t),
                subtitle: Text('10 أسئلة · أفضل نتيجة ${_store.best(t.name)}%', key: Key('best-${t.name}')),
                onTap: () => _start(b, t),
              ),
            if (b.names.isNotEmpty)
              _LearnTile(
                tileKey: const Key('open-flash'),
                icon: Icons.style,
                title: 'بطاقات أسماء الله الحسنى',
                subtitle: const Text('اقلب البطاقة لترى المعنى'),
                onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(
                    builder: (_) => Directionality(
                        textDirection: TextDirection.rtl,
                        child: FlashcardsPage(names: b.names.where((n) => n.state.isEmpty && n.meaning.isNotEmpty).toList())))),
              ),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('الأسئلة تُولَّد من بيانات المصحف (تنزيل) وقائمة الأسماء داخل التطبيق ولا تتضمن نصاً مكتوباً يدوياً.', key: Key('learn-note'), style: TextStyle(fontSize: 12)),
            ),
          ]);
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.v, this.l, this.i);
  final String v, l;
  final IconData i;
  @override
  Widget build(BuildContext context) => Column(children: <Widget>[Icon(i), Text(v, style: Theme.of(context).textTheme.titleLarge), Text(l, style: const TextStyle(fontSize: 11))]);
}

class QuizPage extends StatefulWidget {
  const QuizPage({super.key, required this.topic, required this.questions, required this.store, this.daily = false});
  final bool daily;
  final LearnTopic topic;
  final List<Question> questions;
  final LearnStore store;
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  int _i = 0, _score = 0;
  int? _picked;
  final List<Question> _wrong = <Question>[];
  bool _done = false;

  void _pick(int k) {
    if (_picked != null) return;
    final q = widget.questions[_i];
    setState(() {
      _picked = k;
      if (k == q.correct) {
        _score++;
      } else {
        _wrong.add(q);
      }
    });
  }

  Future<void> _next() async {
    if (_i + 1 >= widget.questions.length) {
      await widget.store.record(widget.topic.name, _score, widget.questions.length);
      if (widget.daily) await widget.store.recordDaily(_score);
      setState(() => _done = true);
    } else {
      setState(() {
        _i++;
        _picked = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_done) {
      final n = widget.questions.length;
      return Scaffold(
        appBar: AppBar(title: const Text('النتيجة')),
        body: ListView(padding: const EdgeInsets.all(16), children: <Widget>[
          Center(child: Text('$_score / $n', key: const Key('quiz-score'), style: Theme.of(context).textTheme.displayMedium)),
          Center(child: Text(_score == n ? 'ممتاز! إجابات كاملة' : _score >= n * 0.7 ? 'أحسنت' : 'واصل المراجعة')),
          if (_wrong.isNotEmpty) const Padding(padding: EdgeInsets.only(top: 16), child: Text('راجع أخطاءك:')),
          for (final q in _wrong)
            Card(child: Padding(padding: const EdgeInsets.all(12), child: Text('${q.prompt}\n\n${q.explanation}'))),
          FilledButton(key: const Key('quiz-close'), onPressed: () => Navigator.of(context).pop(), child: const Text('إنهاء')),
        ]),
      );
    }
    final q = widget.questions[_i];
    return Scaffold(
      appBar: AppBar(title: Text(learnTopicTitle(widget.topic))),
      body: ListView(padding: const EdgeInsets.all(16), children: <Widget>[
        TweenAnimationBuilder<double>(
          tween: Tween<double>(end: (_i + 1) / widget.questions.length),
          duration: const Duration(milliseconds: 350),
          builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, borderRadius: BorderRadius.circular(8)),
        ),
        const SizedBox(height: 6),
        Text('السؤال ${_i + 1} من ${widget.questions.length}', key: const Key('quiz-progress')),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Text(q.prompt, key: ValueKey<int>(_i), style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: 16),
        for (var k = 0; k < q.options.length; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: _picked == null
                    ? cs.surfaceContainerHighest
                    : k == q.correct
                        ? Colors.green.withValues(alpha: 0.25)
                        : k == _picked
                            ? Colors.red.withValues(alpha: 0.25)
                            : cs.surfaceContainerHighest,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  key: Key('opt-$k'),
                  title: Text(q.options[k]),
                  trailing: _picked == null ? null : Icon(k == q.correct ? Icons.check_circle : k == _picked ? Icons.cancel : null),
                  onTap: () => _pick(k),
                ),
              ),
            ),
          ),
        if (_picked != null) ...<Widget>[
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(q.explanation, key: const Key('quiz-explain')))),
          FilledButton(key: const Key('quiz-next'), onPressed: _next, child: Text(_i + 1 >= widget.questions.length ? 'عرض النتيجة' : 'التالي')),
        ],
      ]),
    );
  }
}

class FlashcardsPage extends StatefulWidget {
  const FlashcardsPage({super.key, required this.names});
  final List<QuranName> names;
  @override
  State<FlashcardsPage> createState() => _FlashcardsPageState();
}

class _FlashcardsPageState extends State<FlashcardsPage> {
  int _i = 0;
  bool _back = false;
  @override
  Widget build(BuildContext context) {
    final n = widget.names[_i];
    return Scaffold(
      appBar: AppBar(title: Text('${_i + 1} / ${widget.names.length}', key: const Key('flash-count'))),
      body: Column(children: <Widget>[
        Expanded(
          child: GestureDetector(
            key: const Key('flash-card'),
            onTap: () => setState(() => _back = !_back),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Card(
                key: ValueKey<bool>(_back),
                margin: const EdgeInsets.all(24),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_back ? n.meaning : n.name,
                        key: const Key('flash-text'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: <Widget>[
            IconButton(key: const Key('flash-prev'), icon: const Icon(Icons.chevron_right), onPressed: _i > 0 ? () => setState(() { _i--; _back = false; }) : null),
            IconButton(key: const Key('flash-next'), icon: const Icon(Icons.chevron_left), onPressed: _i + 1 < widget.names.length ? () => setState(() { _i++; _back = false; }) : null),
          ]),
        ),
      ]),
    );
  }
}

class _LearnTile extends StatelessWidget {
  const _LearnTile({required this.tileKey, required this.icon, required this.title, required this.subtitle, required this.onTap});
  final Key tileKey;
  final IconData icon;
  final String title;
  final Widget subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        key: tileKey,
        color: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.outline)),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: <Widget>[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: p.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)),
                child: Icon(icon, color: p.primary, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Text(title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  DefaultTextStyle(style: tt.bodySmall!.copyWith(color: p.textSecondary), child: subtitle),
                ]),
              ),
              Icon(Icons.chevron_left, color: p.textSecondary),
            ]),
          ),
        ),
      ),
    );
  }
}
