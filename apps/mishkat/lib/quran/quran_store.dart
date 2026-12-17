import 'page_lines.dart';
import 'package:flutter/foundation.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A verse reference.
@immutable
class AyahRef {
  const AyahRef(this.sura, this.aya);
  final int sura;
  final int aya;
  int get key => sura * 1000 + aya;

  static AyahRef fromKey(int k) => AyahRef(k ~/ 1000, k % 1000);

  @override
  bool operator ==(Object o) => o is AyahRef && o.sura == sura && o.aya == aya;
  @override
  int get hashCode => key;
}

/// Persistent reader state: last reading position, favorites, bookmarks,
/// selected reciter and repeat count. Everything is stored on the device.
class QuranStore extends ChangeNotifier {
  QuranStore({required this.data, required this.tafsir, required SharedPreferences prefs})
      : _prefs = prefs {
    _lastPage = (prefs.getInt(_kPage) ?? 1).clamp(1, QuranData.pageCount);
    _favorites = _readList(_kFav);
    _bookmarks = _readList(_kBookmarks);
    _reciterId = prefs.getString(_kReciter) ?? alafasy.id;
    _repeat = (prefs.getInt(_kRepeat) ?? 1).clamp(1, 20);
  }

  final QuranData data;

  /// Printed 15-line layout when available (set once at start-up); null → flowing text everywhere.
  PageLayout? layout;
  final Tafsir tafsir;
  final SharedPreferences _prefs;

  static const _kPage = 'quran.lastPage';
  static const _kFav = 'quran.favorites';
  static const _kBookmarks = 'quran.bookmarks';
  static const _kReciter = 'quran.reciter';
  static const _kRepeat = 'quran.repeat';

  late int _lastPage;
  late List<int> _favorites;
  late List<int> _bookmarks;
  late String _reciterId;
  late int _repeat;

  List<int> _readList(String k) => (_prefs.getStringList(k) ?? const <String>[])
      .map(int.tryParse)
      .whereType<int>()
      .where((k) => data.ayah(k ~/ 1000, k % 1000) != null)
      .toList();

  /// Last page the reader was on (1..604).
  int get lastPage => _lastPage;

  Future<void> saveLastPage(int page) async {
    final p = page.clamp(1, QuranData.pageCount);
    if (p == _lastPage) return;
    _lastPage = p;
    await _prefs.setInt(_kPage, p);
  }

  List<AyahRef> get favorites => _favorites.map(AyahRef.fromKey).toList(growable: false);
  List<AyahRef> get bookmarks => _bookmarks.map(AyahRef.fromKey).toList(growable: false);

  bool isFavorite(AyahRef a) => _favorites.contains(a.key);
  bool isBookmarked(AyahRef a) => _bookmarks.contains(a.key);

  Future<void> toggleFavorite(AyahRef a) async {
    _favorites.contains(a.key) ? _favorites.remove(a.key) : _favorites.insert(0, a.key);
    notifyListeners();
    await _prefs.setStringList(_kFav, _favorites.map((e) => '$e').toList());
  }

  Future<void> toggleBookmark(AyahRef a) async {
    _bookmarks.contains(a.key) ? _bookmarks.remove(a.key) : _bookmarks.insert(0, a.key);
    notifyListeners();
    await _prefs.setStringList(_kBookmarks, _bookmarks.map((e) => '$e').toList());
  }

  String get reciterId => _reciterId;
  int get repeat => _repeat;

  Future<void> setReciter(String id) async {
    _reciterId = id;
    notifyListeners();
    await _prefs.setString(_kReciter, id);
  }

  Future<void> setRepeat(int n) async {
    _repeat = n.clamp(1, 20);
    notifyListeners();
    await _prefs.setInt(_kRepeat, _repeat);
  }
}
