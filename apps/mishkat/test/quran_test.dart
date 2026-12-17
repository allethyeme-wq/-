import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mishkat_app/quran/audio/audio_downloads.dart';
import 'package:mishkat_app/quran/audio/audio_engine.dart';
import 'package:mishkat_app/quran/audio/recitation_controller.dart';
import 'package:mishkat_app/quran/ayah_sheet.dart';
import 'package:mishkat_app/quran/index_page.dart';
import 'package:mishkat_app/quran/quran_store.dart';
import 'package:mishkat_app/quran/reader_page.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _dir = '../../packages/quran/assets/data/';

class FakeEngine implements AudioEngine {
  final List<String> started = <String>[];
  final StreamController<void> _done = StreamController<void>.broadcast();
  final StreamController<Object> _err = StreamController<Object>.broadcast();
  bool paused = false;
  bool stopped = false;
  @override
  Future<void> start(String source) async {
    started.add(source);
    paused = false;
  }

  @override
  Future<void> pause() async => paused = true;
  @override
  Future<void> resume() async => paused = false;
  @override
  Future<void> stop() async => stopped = true;
  @override
  Stream<void> get completed => _done.stream;
  @override
  Stream<Object> get errors => _err.stream;
  void finish() => _done.add(null);
  void fail() => _err.add('boom');
  @override
  Future<void> dispose() async {}
}

(QuranData, Tafsir) loadData() => (
      QuranData.parse(File('${_dir}quran-uthmani.txt').readAsStringSync(),
          File('${_dir}quran-data.xml').readAsStringSync()),
      Tafsir.parse(File('${_dir}tafsir-muyassar.json').readAsStringSync()),
    );

Future<QuranStore> makeStore([Map<String, Object> initial = const {}]) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final (d, t) = loadData();
  return QuranStore(data: d, tafsir: t, prefs: prefs);
}

/// Reciters ship disabled until permissions exist; tests enable them explicitly.
RemoteConfig withReciters() => RemoteConfig.defaults()
    .withFeature('reciterAlafasy', true)
    .withFeature('reciterSudais', true)
    .withFeature('reciterMasad', true);

Future<void> pump(Duration d) => Future<void>.delayed(d);

void main() {
  group('QuranStore persistence', () {
    test('last page, favorites, bookmarks, reciter, repeat survive restart', () async {
      final s = await makeStore();
      expect(s.lastPage, 1);
      await s.saveLastPage(77);
      await s.toggleFavorite(const AyahRef(2, 255));
      await s.toggleBookmark(const AyahRef(18, 10));
      await s.setReciter('sudais');
      await s.setRepeat(3);
      final prefs = await SharedPreferences.getInstance();
      final (d, t) = loadData();
      final s2 = QuranStore(data: d, tafsir: t, prefs: prefs);
      expect(s2.lastPage, 77);
      expect(s2.isFavorite(const AyahRef(2, 255)), isTrue);
      expect(s2.isBookmarked(const AyahRef(18, 10)), isTrue);
      expect(s2.reciterId, 'sudais');
      expect(s2.repeat, 3);
      await s2.toggleFavorite(const AyahRef(2, 255));
      expect(s2.isFavorite(const AyahRef(2, 255)), isFalse);
    });

    test('invalid stored values are ignored', () async {
      final s = await makeStore({
        'quran.lastPage': 9999,
        'quran.favorites': <String>['2255', 'abc', '999999'],
      });
      expect(s.lastPage, 604);
      expect(s.favorites, [const AyahRef(2, 255)]);
    });
  });

  group('RecitationController', () {
    test('plays an ayah range with repeat, in order, via everyayah URLs', () async {
      final (d, _) = loadData();
      final e = FakeEngine();
      final c = RecitationController(engine: e, data: d);
      await c.playRange(alafasy, 1, 1, 3, repeat: 2);
      expect(e.started.length, 1);
      for (var i = 0; i < 5; i++) {
        e.finish();
        await pump(Duration.zero);
      }
      expect(e.started, <String>[
        'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
        'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
        'https://everyayah.com/data/Alafasy_128kbps/001002.mp3',
        'https://everyayah.com/data/Alafasy_128kbps/001002.mp3',
        'https://everyayah.com/data/Alafasy_128kbps/001003.mp3',
        'https://everyayah.com/data/Alafasy_128kbps/001003.mp3',
      ]);
      e.finish();
      await pump(Duration.zero);
      expect(c.active, isFalse);
    });

    test('next/previous ayah, pause/resume, stop', () async {
      final (d, _) = loadData();
      final e = FakeEngine();
      final c = RecitationController(engine: e, data: d);
      await c.playRange(sudais, 2, 255, 257);
      await c.nextAyah();
      expect(c.current, const AyahRef(2, 256));
      await c.previousAyah();
      expect(c.current, const AyahRef(2, 255));
      await c.togglePause();
      expect(e.paused, isTrue);
      expect(c.playing, isFalse);
      await c.togglePause();
      expect(c.playing, isTrue);
      await c.stop();
      expect(c.active, isFalse);
      expect(e.stopped, isTrue);
    });

    test('Masad plays the whole recording once, no per-ayah invention', () async {
      final (d, _) = loadData();
      final e = FakeEngine();
      final c = RecitationController(engine: e, data: d);
      await c.playRange(masad, 88, 1, 26, repeat: 1);
      expect(c.playingWholeClip, isTrue);
      expect(e.started.single, 'https://www.nourelquran.com/force_download.php?id=7337');
      e.finish();
      await pump(Duration.zero);
      expect(c.active, isFalse);
    });

    test('Masad for an uncovered ayah does nothing', () async {
      final (d, _) = loadData();
      final e = FakeEngine();
      final c = RecitationController(engine: e, data: d);
      await c.playRange(masad, 1, 1, 7);
      expect(e.started, isEmpty);
      expect(c.active, isFalse);
    });

    test('engine error surfaces a message and stops', () async {
      final (d, _) = loadData();
      final e = FakeEngine();
      final c = RecitationController(engine: e, data: d);
      await c.playRange(alafasy, 1, 1, 2);
      e.fail();
      await pump(Duration.zero);
      expect(c.error, isNotNull);
      expect(c.active, isFalse);
    });
  });

  group('AudioDownloads (offline)', () {
    test('downloads a sura, then playback uses local files', () async {
      final tmp = Directory.systemTemp.createTempSync('mq');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final requested = <String>[];
      final client = MockClient((req) async {
        requested.add(req.url.toString());
        return http.Response.bytes(<int>[1, 2, 3, 4], 200);
      });
      final dl = AudioDownloads(dir: tmp, client: client);
      expect(dl.isSuraDownloaded(alafasy, 1, 7), isFalse);
      var last = 0;
      await dl.downloadSura(alafasy, 1, 7, onProgress: (d, t) => last = d);
      expect(last, 7);
      expect(requested.length, 7);
      expect(dl.isSuraDownloaded(alafasy, 1, 7), isTrue);
      final local = dl.localFor(alafasy.ayahUrl(1, 1)!);
      expect(local, isNotNull);
      // second call downloads nothing
      await dl.downloadSura(alafasy, 1, 7);
      expect(requested.length, 7);

      final (d, _) = loadData();
      final e = FakeEngine();
      final c = RecitationController(engine: e, data: d, downloads: dl);
      await c.playRange(alafasy, 1, 1, 1);
      expect(e.started.single, local);

      await dl.deleteSura(alafasy, 1, 7);
      expect(dl.isSuraDownloaded(alafasy, 1, 7), isFalse);
    });

    test('failed download leaves nothing behind and throws', () async {
      final tmp = Directory.systemTemp.createTempSync('mq');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final dl = AudioDownloads(dir: tmp, client: MockClient((_) async => http.Response('no', 404)));
      await expectLater(dl.downloadSura(alafasy, 1, 7), throwsA(isA<HttpException>()));
      expect(dl.isSuraDownloaded(alafasy, 1, 7), isFalse);
    });

    test('Masad sura download uses only its clips', () async {
      final tmp = Directory.systemTemp.createTempSync('mq');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final dl = AudioDownloads(dir: tmp, client: MockClient((_) async => http.Response.bytes(<int>[9], 200)));
      expect(dl.urlsForSura(masad, 19, 98).length, 2);
      expect(dl.urlsForSura(masad, 1, 7), isEmpty);
      await dl.downloadSura(masad, 88, 26);
      expect(dl.isSuraDownloaded(masad, 88, 26), isTrue);
    });
  });

  group('Reader UI', () {
    Future<(QuranStore, RecitationController, FakeEngine)> boot(
      WidgetTester t, {
      RemoteConfig? config,
      int? startPage,
      Map<String, Object> prefs = const {},
    }) async {
      final store = (await t.runAsync(() => makeStore(prefs)))!;
      final engine = FakeEngine();
      final player = RecitationController(engine: engine, data: store.data);
      await t.pumpWidget(MaterialApp(
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ReaderPage(
              store: store,
              player: player,
              config: config ?? withReciters(),
              startPage: startPage),
        ),
      ));
      await t.pump();
      return (store, player, engine);
    }

    void tapNthAyah(WidgetTester t, int n) {
      final recs = <TapGestureRecognizer>[];
      void walk(InlineSpan s) {
        if (s is TextSpan) {
          if (s.recognizer is TapGestureRecognizer) recs.add(s.recognizer! as TapGestureRecognizer);
          s.children?.forEach(walk);
        }
      }

      for (final rt in t.widgetList<RichText>(find.byType(RichText))) {
        walk(rt.text);
      }
      recs[n].onTap!();
    }

    testWidgets('opens at the saved reading position', (t) async {
      await boot(t, prefs: {'quran.lastPage': 50});
      expect(find.byKey(const ValueKey('page-50')), findsOneWidget);
    });

    testWidgets('swiping turns the page and saves the position', (t) async {
      final (store, _, _) = await boot(t);
      expect(find.byKey(const ValueKey('page-1')), findsOneWidget);
      // RTL: next page is a swipe from left to right.
      await t.drag(find.byKey(const ValueKey('mushaf-pages')), const Offset(600, 0));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('page-2')), findsOneWidget);
      expect(store.lastPage, 2);
    });

    test('all 604 pages: non-empty, contiguous, cover each of the 6236 ayat exactly once', () {
      final (data, _) = loadData();
      var su = 1;
      var ay = 1;
      var total = 0;
      for (var p = 1; p <= QuranData.pageCount; p++) {
        final ayat = data.ayatOfPage(p);
        expect(ayat, isNotEmpty, reason: 'page $p');
        for (final a in ayat) {
          expect((a.sura, a.aya), (su, ay), reason: 'page $p must continue where the previous ended');
          total++;
          if (ay == data.sura(su).ayas) {
            su++;
            ay = 1;
          } else {
            ay++;
          }
        }
      }
      expect(total, QuranData.ayahCount);
      expect(data.ayatOfPage(1).first.sura, 1);
      expect(data.ayatOfPage(604).last.sura, 114);
      expect(data.ayatOfPage(604).last.aya, 6);
    });

    testWidgets('go-to-page dialog jumps, validates, and the slider shows the page', (t) async {
      final (store, _, _) = await boot(t);
      expect(find.byKey(const ValueKey('page-slider')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('goto-page')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('goto-field')), '700');
      await t.tap(find.byKey(const ValueKey('goto-ok')));
      await t.pumpAndSettle();
      expect(find.textContaining('أدخل رقماً'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('goto-field')), '604');
      await t.tap(find.byKey(const ValueKey('goto-ok')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('page-604')), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const ValueKey('page-indicator'))).data, '604');
      expect(store.lastPage, 604);
    });

    testWidgets('first page shows the Fatiha header and 7 tappable ayat', (t) async {
      await boot(t);
      expect(find.byKey(const ValueKey('sura-header-1')), findsOneWidget);
      var n = 0;
      for (final rt in t.widgetList<RichText>(find.byType(RichText))) {
        void walk(InlineSpan s) {
          if (s is TextSpan) {
            if (s.recognizer != null) n++;
            s.children?.forEach(walk);
          }
        }

        walk(rt.text);
      }
      expect(n, 7);
    });

    testWidgets('tap ayah → sheet with all six actions', (t) async {
      await boot(t);
      tapNthAyah(t, 0);
      await t.pumpAndSettle();
      for (final k in ['tafsir', 'listen', 'favorite', 'bookmark', 'repeat', 'return']) {
        expect(find.byKey(ValueKey('act-$k')), findsOneWidget, reason: k);
      }
    });

    testWidgets('tafsir shows the Al-Muyassar text with attribution', (t) async {
      final (store, _, _) = await boot(t);
      tapNthAyah(t, 0);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('act-tafsir')));
      await t.pumpAndSettle();
      final shown = t.widget<SelectableText>(find.byKey(const ValueKey('tafsir-text'))).data;
      expect(shown, store.tafsir.of(1, 1)!.text);
      await t.scrollUntilVisible(find.byKey(const ValueKey('tafsir-attribution')), 100,
          scrollable: find.byType(Scrollable).last);
      expect(t.widget<Text>(find.byKey(const ValueKey('tafsir-attribution'))).data, contains('QuranEnc.com'));
    });

    testWidgets('favorite and bookmark toggle and persist', (t) async {
      final (store, _, _) = await boot(t);
      tapNthAyah(t, 1);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('act-favorite')));
      await t.tap(find.byKey(const ValueKey('act-bookmark')));
      await t.pumpAndSettle();
      expect(store.isFavorite(const AyahRef(1, 2)), isTrue);
      expect(store.isBookmarked(const AyahRef(1, 2)), isTrue);
    });

    testWidgets('return to reading position jumps back to the saved page', (t) async {
      final (store, _, _) = await boot(t);
      await t.drag(find.byKey(const ValueKey('mushaf-pages')), const Offset(600, 0));
      await t.pumpAndSettle();
      await store.saveLastPage(1);
      tapNthAyah(t, 0);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('act-return')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('page-1')), findsOneWidget);
    });

    testWidgets('hidden buttons from remote config are not shown', (t) async {
      final cfg = withReciters().withButton('quran.tafsir', false).withFeature('favorites', false);
      await boot(t, config: cfg);
      tapNthAyah(t, 0);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('act-tafsir')), findsNothing);
      expect(find.byKey(const ValueKey('act-favorite')), findsNothing);
      expect(find.byKey(const ValueKey('act-listen')), findsOneWidget);
    });

    testWidgets('listen dialog starts playback with range and repeat', (t) async {
      final (store, player, engine) = await boot(t);
      tapNthAyah(t, 0);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('act-listen')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('reciter-alafasy')), findsOneWidget);
      expect(find.byKey(const ValueKey('reciter-sudais')), findsOneWidget);
      expect(find.byKey(const ValueKey('reciter-masad')), findsNothing); // not covered at 1:1
      await t.tap(find.byKey(const ValueKey('repeat-plus')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('start-play')));
      await t.pumpAndSettle();
      expect(engine.started.first, 'https://everyayah.com/data/Alafasy_128kbps/001001.mp3');
      expect(player.active, isTrue);
      expect(store.repeat, 2);
      expect(find.byKey(const ValueKey('player-title')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('player-stop')));
      await t.pumpAndSettle();
      expect(player.active, isFalse);
    });
  });

  group('Reciter choice (Masad exception)', () {
    Future<void> openListen(WidgetTester t, QuranStore store, RemoteConfig cfg, AyahRef a) async {
      final player = RecitationController(engine: FakeEngine(), data: store.data);
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            key: const ValueKey('go'),
            onPressed: () =>
                showListenDialog(ctx, store: store, player: player, config: cfg, ayah: a),
            child: const Text('go'),
          ),
        ),
      ));
      await t.tap(find.byKey(const ValueKey('go')));
      await t.pumpAndSettle();
    }

    testWidgets('Masad appears where his recording exists', (t) async {
      final store = (await t.runAsync(() => makeStore()))!;
      await openListen(t, store, withReciters(), const AyahRef(88, 1));
      expect(find.byKey(const ValueKey('reciter-masad')), findsOneWidget);
    });

    testWidgets('safe default: with no server config no reciter is offered', (t) async {
      final store = (await t.runAsync(() => makeStore()))!;
      await openListen(t, store, RemoteConfig.defaults(), const AyahRef(88, 1));
      for (final id in ['alafasy', 'sudais', 'masad']) {
        expect(find.byKey(ValueKey('reciter-$id')), findsNothing);
      }
      expect(find.text('لا يتوفر قارئ لهذه الآية.'), findsOneWidget);
      expect(t.widget<FilledButton>(find.byKey(const ValueKey('start-play'))).onPressed, isNull);
    });

    testWidgets('Masad disappears when disabled from the dashboard flag', (t) async {
      final store = (await t.runAsync(() => makeStore()))!;
      final cfg = withReciters().withFeature('reciterMasad', false);
      await openListen(t, store, cfg, const AyahRef(88, 1));
      expect(find.byKey(const ValueKey('reciter-masad')), findsNothing);
      expect(find.byKey(const ValueKey('reciter-alafasy')), findsOneWidget);
    });
  });

  group('Index', () {
    testWidgets('surah / juz / hizb tap pops with the right page', (t) async {
      final store = (await t.runAsync(() => makeStore()))!;
      int? result;
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            key: const ValueKey('go'),
            onPressed: () async =>
                result = await Navigator.of(ctx).push<int>(MaterialPageRoute<int>(builder: (_) => IndexPage(store: store))),
            child: const Text('go'),
          ),
        ),
      ));
      await t.tap(find.byKey(const ValueKey('go')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('sura-2')));
      await t.pumpAndSettle();
      expect(result, 2);

      await t.tap(find.byKey(const ValueKey('go')));
      await t.pumpAndSettle();
      await t.tap(find.text('الأجزاء'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('juz-2')));
      await t.pumpAndSettle();
      expect(result, store.data.pageOfJuz(2));

      await t.tap(find.byKey(const ValueKey('go')));
      await t.pumpAndSettle();
      await t.tap(find.text('الأحزاب'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('hizb-1')));
      await t.pumpAndSettle();
      expect(result, 1);
    });
  });
}
