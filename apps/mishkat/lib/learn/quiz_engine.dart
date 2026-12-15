import 'dart:math';

import 'package:mishkat_quran/mishkat_quran.dart';

import '../names/names_page.dart';

class Question {
  const Question({required this.topic, required this.prompt, required this.options, required this.correct, required this.explanation});
  final String topic;
  final String prompt;
  final List<String> options;
  final int correct;
  final String explanation;
}

enum LearnTopic { quran, names, mixed }

String learnTopicTitle(LearnTopic t) => switch (t) {
      LearnTopic.quran => 'القرآن الكريم',
      LearnTopic.names => 'أسماء الله الحسنى',
      LearnTopic.mixed => 'منوّع',
    };

/// Builds questions ONLY from data already verified in the app (Tanzil metadata/text; names list with its meanings).
/// Nothing is typed by hand, so no religious statement can be invented here.
enum LearnLevel { easy, medium, hard }

class QuizEngine {
  QuizEngine(this.data, this.names, {int? seed}) : _r = Random(seed);
  final QuranData data;
  final List<QuranName> names;
  final Random _r;

  List<String> _shuffle(String correct, Iterable<String> distractors, [int n = 3]) {
    final pool = distractors.toSet()..remove(correct);
    final d = pool.toList()..shuffle(_r);
    return <String>[correct, ...d.take(n)]..shuffle(_r);
  }

  SuraInfo _sura() => data.suras[_r.nextInt(data.suras.length)];

  Question ayas() {
    final s = _sura();
    final others = <String>{};
    while (others.length < 6) {
      final v = (s.ayas + _r.nextInt(21) - 10).clamp(2, 300);
      if (v != s.ayas) others.add('$v');
    }
    final o = _shuffle('${s.ayas}', others);
    return Question(topic: 'quran', prompt: 'كم عدد آيات سورة ${s.name}؟', options: o, correct: o.indexOf('${s.ayas}'),
        explanation: 'عدد آيات سورة ${s.name} ${s.ayas} (حسب ترقيم مصحف تنزيل).');
  }

  Question type() {
    final s = _sura();
    final c = s.isMeccan ? 'مكية' : 'مدنية';
    const o = <String>['مكية', 'مدنية'];
    return Question(topic: 'quran', prompt: 'سورة ${s.name}: مكية أم مدنية؟', options: o, correct: o.indexOf(c),
        explanation: 'سورة ${s.name} $c بحسب بيانات تنزيل، وهي السورة رقم ${s.index} في المصحف.');
  }

  Question order() {
    final s = _sura();
    final o = _shuffle('${s.index}', List<String>.generate(114, (i) => '${i + 1}').where((x) => (int.parse(x) - s.index).abs() < 12));
    return Question(topic: 'quran', prompt: 'ما رقم سورة ${s.name} في ترتيب المصحف؟', options: o, correct: o.indexOf('${s.index}'),
        explanation: 'سورة ${s.name} هي رقم ${s.index} في المصحف.');
  }

  Question next() {
    final s = data.suras[_r.nextInt(113)];
    final n = data.suras[s.index];
    final o = _shuffle(n.name, data.suras.map((e) => e.name));
    return Question(topic: 'quran', prompt: 'ما السورة التي تلي سورة ${s.name} في المصحف؟', options: o, correct: o.indexOf(n.name),
        explanation: 'تلي سورة ${s.name} سورة ${n.name}.');
  }

  Question ayahSura() {
    for (var i = 0; i < 200; i++) {
      final a = data.ayat[_r.nextInt(data.ayat.length)];
      final words = a.text.split(' ');
      if (words.length < 4 || words.length > 12 || a.aya == 1) continue;
      final s = data.suras[a.sura - 1];
      final o = _shuffle(s.name, data.suras.map((e) => e.name));
      return Question(topic: 'quran', prompt: 'في أي سورة وردت الآية:\n﴿${a.text}﴾', options: o, correct: o.indexOf(s.name),
          explanation: 'الآية ${a.aya} من سورة ${s.name}.');
    }
    return ayas();
  }

  Question juzStart() {
    final j = data.juz[_r.nextInt(30)];
    final s = data.suras[j.sura - 1];
    final o = _shuffle(s.name, data.suras.map((e) => e.name));
    return Question(topic: 'quran', prompt: 'يبدأ الجزء ${j.index} من المصحف في سورة…', options: o, correct: o.indexOf(s.name),
        explanation: 'يبدأ الجزء ${j.index} من الآية ${j.aya} من سورة ${s.name}.');
  }

  Question nameMeaning() {
    final ok = names.where((n) => n.state.isEmpty && n.meaning.isNotEmpty).toList();
    final n = ok[_r.nextInt(ok.length)];
    final o = _shuffle(n.meaning, ok.map((e) => e.meaning));
    return Question(topic: 'names', prompt: 'ما معنى اسم الله «${n.name}»؟', options: o, correct: o.indexOf(n.meaning),
        explanation: '«${n.name}»: ${n.meaning}\n(معانٍ مختصرة من إعداد التطبيق وليست نقلاً عن كتاب).');
  }

  Question nameFromMeaning() {
    final ok = names.where((n) => n.state.isEmpty && n.meaning.isNotEmpty).toList();
    final n = ok[_r.nextInt(ok.length)];
    final o = _shuffle(n.name, ok.map((e) => e.name));
    return Question(topic: 'names', prompt: 'أيّ اسم من أسماء الله يدل على: ${n.meaning}', options: o, correct: o.indexOf(n.name),
        explanation: 'هو اسم الله «${n.name}».');
  }

  Question one(LearnTopic t, [LearnLevel? level]) {
    final byLevel = <LearnLevel, Set<Question Function()>>{
      LearnLevel.easy: <Question Function()>{type, order, ayas, nameMeaning},
      LearnLevel.medium: <Question Function()>{next, juzStart, nameMeaning, nameFromMeaning},
      LearnLevel.hard: <Question Function()>{ayahSura, juzStart, nameFromMeaning},
    };
    final all = <Question Function()>[
      if (t != LearnTopic.names) ...<Question Function()>[ayas, type, order, next, ayahSura, juzStart],
      if (t != LearnTopic.quran) ...<Question Function()>[nameMeaning, nameFromMeaning],
    ];
    final gens = level == null ? all : all.where(byLevel[level]!.contains).toList();
    return (gens.isEmpty ? all : gens)[_r.nextInt(gens.isEmpty ? all.length : gens.length)]();
  }

  List<Question> build(LearnTopic t, int count, {LearnLevel? level}) {
    final seen = <String>{};
    final out = <Question>[];
    var guard = 0;
    while (out.length < count && guard++ < count * 20) {
      final q = one(t, level);
      if (seen.add(q.prompt)) out.add(q);
    }
    return out;
  }
}
