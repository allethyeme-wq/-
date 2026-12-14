String arabicDigits(int n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return '$n'.split('').map((c) => d[int.parse(c)]).join();
}

/// Latin digits for counters, statistics and results (the Arabic-Indic zero renders as a tiny dot).
String latinDigits(int n) => '$n';
