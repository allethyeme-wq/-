import 'dart:math';

import 'package:flutter/material.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import '../ui/mishkat_ui.dart';
import 'quran_store.dart';

/// "Which sura is this ayah from?" — the ayah text is the unmodified Tanzil text; options are real sura names.
class SuraQuestion {
  const SuraQuestion(this.sura, this.aya, this.text, this.options, this.correctIndex);
  final int sura;
  final int aya;
  final String text;
  final List<String> options;
  final int correctIndex;
}

/// Deterministic for [seed]. Skips very short ayat (opening letters) so the question is answerable.
SuraQuestion buildSuraQuestion(QuranData data, int seed) {
  final rnd = Random(seed);
  Ayah a;
  do {
    final s = 1 + rnd.nextInt(114);
    final n = 1 + rnd.nextInt(data.sura(s).ayas);
    a = data.ayah(s, n)!;
  } while (a.text.trim().split(RegExp(r'\s+')).length < 5 || a.sura == 1);
  final names = <int>{a.sura};
  while (names.length < 4) {
    names.add(1 + rnd.nextInt(114));
  }
  final list = names.toList()..shuffle(rnd);
  return SuraQuestion(a.sura, a.aya, a.text, <String>[for (final i in list) data.sura(i).name], list.indexOf(a.sura));
}

/// Ayat for flashcards: the reader's favourites and bookmarks first, otherwise a seeded random set.
List<AyahRef> flashcardDeck(QuranStore store, {int size = 10, int seed = 1}) {
  final mine = <AyahRef>{...store.favorites, ...store.bookmarks}.toList();
  if (mine.isNotEmpty) return mine;
  final rnd = Random(seed);
  final out = <AyahRef>[];
  while (out.length < size) {
    final s = 1 + rnd.nextInt(114);
    final n = 1 + rnd.nextInt(store.data.sura(s).ayas);
    final r = AyahRef(s, n);
    if (!out.contains(r)) out.add(r);
  }
  return out;
}

class QuranModesPage extends StatelessWidget {
  const QuranModesPage({super.key, required this.store});
  final QuranStore store;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final p = context.mishkat.palette;
    Widget tile(String key, IconData icon, String title, String sub, Widget Function() page) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PressCard(
            key: ValueKey(key),
            onTap: () => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => Directionality(textDirection: TextDirection.rtl, child: page()))),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: <Widget>[
                IconBadge(icon),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: <Widget>[
                  Text(title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(sub, style: tt.bodySmall?.copyWith(color: p.textSecondary)),
                ])),
                const Icon(Icons.chevron_left),
              ]),
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('أوضاع القرآن')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: <Widget>[
        tile('mode-quiz', Icons.quiz_outlined, 'من أي سورة هذه الآية؟', 'عشرة أسئلة بنص المصحف كما هو', () => SuraQuizPage(store: store)),
        tile('mode-cards', Icons.style_outlined, 'بطاقات الآيات', 'آياتك المفضّلة والمعلَّمة، وإلا آيات متنوعة', () => FlashcardsPage(store: store)),
        Text('النصوص من مصحف تنزيل دون أي تعديل.', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
      ]),
    );
  }
}

class SuraQuizPage extends StatefulWidget {
  const SuraQuizPage({super.key, required this.store, this.seed = 7, this.count = 10});
  final QuranStore store;
  final int seed;
  final int count;
  @override
  State<SuraQuizPage> createState() => _SuraQuizPageState();
}

class _SuraQuizPageState extends State<SuraQuizPage> {
  int _i = 0;
  int _score = 0;
  int? _picked;
  late SuraQuestion _q = buildSuraQuestion(widget.store.data, widget.seed);

  void _next() => setState(() {
        _i++;
        _picked = null;
        if (_i < widget.count) _q = buildSuraQuestion(widget.store.data, widget.seed + _i * 31);
      });

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    if (_i >= widget.count) {
      return Scaffold(
        appBar: AppBar(title: const Text('النتيجة')),
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
            Text('$_score / ${widget.count}', key: const ValueKey('quiz-score'), style: tt.displayMedium?.copyWith(color: p.primary, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            FilledButton(key: const ValueKey('quiz-again'), onPressed: () => setState(() {
                  _i = 0;
                  _score = 0;
                  _picked = null;
                }), child: const Text('أعد الاختبار')),
          ]),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text('السؤال ${_i + 1} من ${widget.count}')),
      body: ListView(padding: const EdgeInsets.all(16), children: <Widget>[
        LinearProgressIndicator(value: _i / widget.count, borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 16),
        SectionCard(
          child: Text(_q.text, key: const ValueKey('quiz-ayah'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 26, height: 2.1)),
        ),
        const SizedBox(height: 14),
        for (var k = 0; k < _q.options.length; k++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: _picked == null ? null : (k == _q.correctIndex ? Colors.green.withValues(alpha: 0.16) : (k == _picked ? Colors.red.withValues(alpha: 0.14) : null)),
              ),
              child: OutlinedButton(
                key: ValueKey('opt-$k'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                onPressed: _picked != null
                    ? null
                    : () => setState(() {
                          _picked = k;
                          if (k == _q.correctIndex) _score++;
                        }),
                child: Text('سورة ${_q.options[k]}', style: const TextStyle(fontSize: 17)),
              ),
            ),
          ),
        if (_picked != null) ...<Widget>[
          Text(_picked == _q.correctIndex ? 'أحسنت' : 'الصحيح: سورة ${_q.options[_q.correctIndex]}، الآية ${_q.aya}', key: const ValueKey('quiz-feedback'), textAlign: TextAlign.center),
          const SizedBox(height: 10),
          FilledButton(key: const ValueKey('quiz-next'), onPressed: _next, child: Text(_i + 1 == widget.count ? 'النتيجة' : 'التالي')),
        ],
      ]),
    );
  }
}

class FlashcardsPage extends StatefulWidget {
  const FlashcardsPage({super.key, required this.store});
  final QuranStore store;
  @override
  State<FlashcardsPage> createState() => _FlashcardsPageState();
}

class _FlashcardsPageState extends State<FlashcardsPage> {
  late final List<AyahRef> _deck = flashcardDeck(widget.store);
  int _i = 0;
  bool _back = false;

  @override
  Widget build(BuildContext context) {
    final p = context.mishkat.palette;
    final tt = Theme.of(context).textTheme;
    final r = _deck[_i];
    final data = widget.store.data;
    final text = data.ayah(r.sura, r.aya)!.text;
    return Scaffold(
      appBar: AppBar(title: Text('البطاقة ${_i + 1} من ${_deck.length}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: <Widget>[
          Expanded(
            child: GestureDetector(
              key: const ValueKey('flash-card'),
              onTap: () => setState(() => _back = !_back),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(a), child: c)),
                child: SectionCard(
                  key: ValueKey('$_i-$_back'),
                  child: SizedBox(
                    width: double.infinity,
                    child: Center(
                      child: SingleChildScrollView(
                        child: _back
                            ? Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
                                Text('سورة ${data.sura(r.sura).name}', key: const ValueKey('flash-answer'), style: tt.headlineSmall?.copyWith(color: p.primary, fontWeight: FontWeight.w800)),
                                const SizedBox(height: 8),
                                Text('الآية ${r.aya}', style: tt.titleMedium),
                              ])
                            : Text(text, key: const ValueKey('flash-text'), textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'KFGQPCHafs', package: 'mishkat_quran', fontSize: 28, height: 2.2)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(_back ? 'المس البطاقة للرجوع' : 'اذكر السورة ورقم الآية ثم المس البطاقة للتحقق', style: tt.bodySmall?.copyWith(color: p.textSecondary)),
          const SizedBox(height: 10),
          Row(children: <Widget>[
            Expanded(child: OutlinedButton(key: const ValueKey('flash-prev'), onPressed: _i == 0 ? null : () => setState(() { _i--; _back = false; }), child: const Text('السابقة'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(key: const ValueKey('flash-next'), onPressed: _i + 1 >= _deck.length ? null : () => setState(() { _i++; _back = false; }), child: const Text('التالية'))),
          ]),
        ]),
      ),
    );
  }
}
