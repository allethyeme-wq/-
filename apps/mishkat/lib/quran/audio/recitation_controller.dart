import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mishkat_quran/mishkat_quran.dart';

import '../quran_store.dart';
import 'audio_downloads.dart';
import 'audio_engine.dart';

class _Item {
  _Item(this.ref, this.url, this.isClip);
  final AyahRef ref;
  final String url;
  final bool isClip;
}

/// Plays an ayah range with a chosen reciter, with per-ayah repeat.
/// Uses downloaded files when present, otherwise streams the catalog URL.
class RecitationController extends ChangeNotifier {
  RecitationController({required this.engine, required this.data, this.downloads}) {
    _subDone = engine.completed.listen((_) => _next());
    _subErr = engine.errors.listen((e) {
      error = 'تعذّر تشغيل التلاوة. تحقق من الاتصال أو نزّل السورة للاستماع دون إنترنت.';
      _active = false;
      playing = false;
      notifyListeners();
    });
  }

  final AudioEngine engine;
  final QuranData data;
  final AudioDownloads? downloads;

  late final StreamSubscription<void> _subDone;
  late final StreamSubscription<Object> _subErr;

  List<_Item> _queue = const [];
  int _i = 0;
  bool _active = false;

  Reciter? reciter;
  AyahRef? current;
  bool playing = false;
  String? error;

  /// True while a queue exists (playing or paused).
  bool get active => _active;

  /// Masad clips play whole (no per-ayah timestamps are published).
  bool get playingWholeClip => _active && _queue.isNotEmpty && _queue[_i].isClip;

  Future<void> playRange(Reciter r, int sura, int from, int to, {int repeat = 1}) async {
    final items = <_Item>[];
    if (r.source == ReciterSource.nourelquran) {
      final clip = r.clipFor(sura, from);
      if (clip == null) return;
      for (var k = 0; k < repeat; k++) {
        items.add(_Item(AyahRef(sura, from), clip.url, true));
      }
    } else {
      for (var a = from; a <= to; a++) {
        final url = r.ayahUrl(sura, a)!;
        for (var k = 0; k < repeat; k++) {
          items.add(_Item(AyahRef(sura, a), url, false));
        }
      }
    }
    if (items.isEmpty) return;
    reciter = r;
    _queue = items;
    _i = 0;
    _active = true;
    error = null;
    await _playCurrent();
  }

  Future<void> _playCurrent() async {
    final it = _queue[_i];
    current = it.ref;
    playing = true;
    notifyListeners();
    final src = downloads?.localFor(it.url) ?? it.url;
    await engine.start(src);
  }

  void _next() {
    if (!_active) return;
    if (_i + 1 < _queue.length) {
      _i++;
      _playCurrent();
    } else {
      _finish();
    }
  }

  void _finish() {
    _active = false;
    playing = false;
    notifyListeners();
  }

  /// Skip to the next different ayah.
  Future<void> nextAyah() async {
    if (!_active) return;
    final cur = _queue[_i].ref;
    var j = _i;
    while (j < _queue.length && _queue[j].ref == cur) {
      j++;
    }
    if (j >= _queue.length) {
      await stop();
      return;
    }
    _i = j;
    await _playCurrent();
  }

  Future<void> previousAyah() async {
    if (!_active) return;
    final cur = _queue[_i].ref;
    var j = _i;
    while (j > 0 && _queue[j].ref == cur) {
      j--;
    }
    // j is now on the last item of the previous ayah; rewind to its first.
    final prev = _queue[j].ref;
    while (j > 0 && _queue[j - 1].ref == prev) {
      j--;
    }
    _i = j;
    await _playCurrent();
  }

  Future<void> togglePause() async {
    if (!_active) return;
    if (playing) {
      await engine.pause();
      playing = false;
    } else {
      await engine.resume();
      playing = true;
    }
    notifyListeners();
  }

  Future<void> stop() async {
    _active = false;
    playing = false;
    await engine.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _subDone.cancel();
    _subErr.cancel();
    engine.dispose();
    super.dispose();
  }
}
