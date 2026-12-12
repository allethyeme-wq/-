import 'package:flutter/services.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

const String _base = 'packages/mishkat_quran/assets/data/';

/// Loads the bundled, unmodified Quran text, metadata and tafsir.
Future<(QuranData, Tafsir)> loadQuranAssets([AssetBundle? bundle]) async {
  final b = bundle ?? rootBundle;
  final text = await b.loadString('${_base}quran-uthmani.txt');
  final xml = await b.loadString('${_base}quran-data.xml');
  final tafsirJson = await b.loadString('${_base}tafsir-muyassar.json');
  return (QuranData.parse(text, xml), Tafsir.parse(tafsirJson));
}
