import 'dart:math';

/// One recitation question: the words of an ayah up to a point, and the next word to choose.
class RecitationQuestion {
  const RecitationQuestion(this.shown, this.options, this.correctIndex);
  final List<String> shown;
  final List<String> options;
  final int correctIndex;
  String get answer => options[correctIndex];
}

/// Builds "what comes next?" questions from the unmodified ayah text. Distractors are other words of the same
/// sura (so they look plausible), falling back to [fallbackWords]. Deterministic for a given [seed].
RecitationQuestion? buildRecitationQuestion(
  String ayahText,
  List<String> suraWords,
  int seed, {
  List<String> fallbackWords = const <String>[],
}) {
  final words = ayahText.trim().split(RegExp(r'\s+'));
  if (words.length < 3) return null;
  final rnd = Random(seed);
  final blank = 1 + rnd.nextInt(words.length - 1); // at least one word is shown
  final correct = words[blank];
  final pool = <String>{...suraWords, ...fallbackWords}..remove(correct);
  final list = pool.toList()..sort();
  if (list.length < 3) return null;
  list.shuffle(rnd);
  final options = <String>[...list.take(3), correct]..shuffle(rnd);
  return RecitationQuestion(words.sublist(0, blank), options, options.indexOf(correct));
}
