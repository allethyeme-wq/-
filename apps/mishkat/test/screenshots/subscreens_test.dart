// Sub-screen screenshots: pages that need a tap or two to reach (adhkar chapter, name details, hifz session,
// sound player). Same device/theme matrix and output layout as screens_test.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/adhkar/adhkar_page.dart';
import 'package:mishkat_app/hifz/hifz_page.dart';
import 'package:mishkat_app/names/names_page.dart';
import 'package:mishkat_app/sounds/sounds_page.dart';
import 'package:mishkat_app/quran/audio/recitation_controller.dart';
import 'package:mishkat_app/quran/page_lines.dart';
import 'package:mishkat_app/quran/quran_modes.dart';
import 'package:mishkat_app/quran/reader_page.dart';
import '../quran_test.dart' show FakeEngine, makeStore;
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _only = String.fromEnvironment('SHOT_ONLY');
const bool _themesMode = bool.fromEnvironment('SHOT_THEMES');
const String _tag = String.fromEnvironment('SHOT_TAG', defaultValue: 'run');
const Map<String, List<double>> _devices = <String, List<double>>{
  'small-360x640': <double>[360, 640, 2],
  'medium-390x844': <double>[390, 844, 2],
  'large-430x932': <double>[430, 932, 2],
  'tablet-768x1024': <double>[768, 1024, 1.5],
};

class _Player implements SoundPlayer {
  @override
  Future<void> play(String p) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> setVolume(double v) async {}
  @override
  Future<void> dispose() async {}
}

Future<void> _settle(WidgetTester t, {int rounds = 14}) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 120));
  }
}

Future<void> _snap(WidgetTester t, GlobalKey key, String device, String name) async {
  await t.pump(const Duration(milliseconds: 400));
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final f = File('build/screenshots/$_tag/$device/$name.png');
    f.createSync(recursive: true);
    f.writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> _loadFont(String family, List<String> paths) async {
  final l = FontLoader(family);
  var any = false;
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) {
      l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
      any = true;
    }
  }
  // ignore: avoid_print
  print('font $family loaded=$any');
  if (any) await l.load();
}

Future<void> _loadFonts() async {
  const ui = '../../packages/shared/fonts/IBMPlexSansArabic-';
  for (final fam in <String>['IBMPlexSansArabic', 'packages/mishkat_shared/IBMPlexSansArabic']) {
    await _loadFont(fam, <String>['${ui}Regular.ttf']);
  }
  await _loadFont('packages/mishkat_quran/KFGQPCHafs', <String>['../../packages/quran/assets/data/UthmanicHafs.ttf']);
  await _loadFont('KFGQPCHafs', <String>['../../packages/quran/assets/data/UthmanicHafs.ttf']);
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    await _loadFont('MaterialIcons', <String>['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  }
}

/// Serves assets straight from disk so the real pages (which read rootBundle) fill with real data.
void _serveAssetsFromDisk() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', (msg) async {
    // ignore: avoid_print
    print('ASSET REQ ${msg == null ? 'null' : utf8.decode(msg.buffer.asUint8List(msg.offsetInBytes, msg.lengthInBytes))}');
    final key = utf8.decode(msg!.buffer.asUint8List(msg.offsetInBytes, msg.lengthInBytes));
    if (key == 'AssetManifest.bin') return const StandardMessageCodec().encodeMessage(<String, Object>{});
    String? path;
    if (key.startsWith('packages/mishkat_quran/')) {
      path = '../../packages/quran/${key.substring('packages/mishkat_quran/'.length)}';
    } else if (key.startsWith('packages/mishkat_shared/')) {
      path = '../../packages/shared/${key.substring('packages/mishkat_shared/'.length)}';
    } else {
      path = key;
    }
    final f = File(path);
    if (!f.existsSync()) {
      // ignore: avoid_print
      print('ASSET MISSING $key -> $path');
      return null;
    }
    return ByteData.sublistView(f.readAsBytesSync());
  });
}


void main() {
  setUpAll(_loadFonts);
  final runs = <MapEntry<String, MishkatThemeSpec>>[];
  final base = kBuiltInThemeSpecs.first;
  if (_themesMode) {
    for (final s in kBuiltInThemeSpecs) {
      runs.add(MapEntry<String, MishkatThemeSpec>('theme-${s.id}', s));
    }
  } else {
    for (final e in _devices.keys) {
      if (_only.isNotEmpty && !e.startsWith(_only)) continue;
      runs.add(MapEntry<String, MishkatThemeSpec>(e, base));
    }
  }
  for (final run in runs) {
    testWidgets('sub-screens on ${run.key}', (t) async {
      _serveAssetsFromDisk();
      await t.runAsync(() async {
        for (final k in <String>[
          'assets/data/names_99.json', 'assets/sounds/sounds.json', 'assets/sounds/img/images.json',
          'packages/mishkat_quran/assets/data/quran-uthmani.txt', 'packages/mishkat_quran/assets/data/quran-data.xml',
          'packages/mishkat_quran/assets/data/tafsir-muyassar.json',
        ]) {
          try {
            await rootBundle.loadString(k);
          } catch (_) {}
        }
      });
      final d = _themesMode ? _devices['medium-390x844']! : _devices[run.key]!;
      t.view.physicalSize = Size(d[0] * d[2], d[1] * d[2]);
      t.view.devicePixelRatio = d[2];
      addTearDown(t.view.reset);
      final dev = _themesMode ? run.key : run.key;
      final key = GlobalKey();

      Future<void> show(Widget page) async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildMishkatTheme(run.value),
            locale: const Locale('ar'),
            supportedLocales: const <Locale>[Locale('ar')],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Directionality(textDirection: TextDirection.rtl, child: page),
          ),
        ));
        await _settle(t);
      }

      // ---- adhkar: chapter list (many chapters + search) and a chapter with counters
      SharedPreferences.setMockInitialValues(<String, Object>{});
      var prefs = await SharedPreferences.getInstance();
      final chapters = parseAdhkar(File('assets/data/adhkar.json').readAsStringSync(), includeAuto: true);
      await show(AdhkarPage(prefs: prefs, loader: () async => chapters, config: RemoteConfig.defaults()));
      await _snap(t, key, dev, '30-adhkar-list');
      await t.tap(find.byKey(const ValueKey('chapter-morning-evening')));
      await _settle(t);
      final firstId = chapters.firstWhere((c) => c.id == 'morning-evening').items.first.id;
      for (var i = 0; i < 4; i++) {
        await t.tap(find.byKey(ValueKey('tap-$firstId')), warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 150));
      }
      await _settle(t, rounds: 6);
      await _snap(t, key, dev, '31-adhkar-chapter');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await _settle(t, rounds: 6);
      await _snap(t, key, dev, '32-adhkar-chapter-scrolled');

      // ---- names: list, an Quranic name, a Sunnah-based one
      await show(NamesPage(prefs: prefs));
      await _settle(t, rounds: 20);
      await _snap(t, key, dev, '40-names-list');
      await t.tap(find.byWidgetPredicate((w) {
        final k = w.key;
        return k is ValueKey<String> && k.value.startsWith('name-') && w is Material;
      }).at(1), warnIfMissed: false);
      await _settle(t);
      await _snap(t, key, dev, '41-name-detail');
      await t.drag(find.byKey(const ValueKey('name-pages')), const Offset(0, -500));
      await _settle(t, rounds: 6);
      await _snap(t, key, dev, '42-name-detail-scrolled');

      // ---- hifz: page with plan, then the session
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      await show(HifzPage(prefs: prefs, config: RemoteConfig.defaults(), now: () => DateTime(2026, 12, 16, 10)));
      await t.tap(find.byKey(const ValueKey('plan-create')));
      await _settle(t, rounds: 6);
      await t.tap(find.byKey(const ValueKey('plan-save')));
      await _settle(t, rounds: 6);
      await _snap(t, key, dev, '50-hifz-plan');
      await t.tap(find.byKey(const ValueKey('plan-today')));
      await _settle(t);
      await _snap(t, key, dev, '51-hifz-session');
      if (find.byKey(const ValueKey('level-all')).evaluate().isNotEmpty) await t.tap(find.byKey(const ValueKey('level-all')), warnIfMissed: false);
      await _settle(t, rounds: 6);
      if (find.byKey(const ValueKey('hidden-0')).evaluate().isNotEmpty) await t.tap(find.byKey(const ValueKey('hidden-0')), warnIfMissed: false);
      await _settle(t, rounds: 6);
      await _snap(t, key, dev, '52-hifz-session-hidden');

      // ---- sounds: list and the floating player (playing, with timer set)
      await show(SoundsPage(config: RemoteConfig.defaults(), player: _Player()));
      await t.runAsync(() async {
        final imgs = await loadSoundImages();
        for (final i in imgs.values) {
          try {
            await precacheImage(AssetImage(i.file), t.element(find.byType(SoundsPage)));
          } catch (_) {}
        }
      });
      await _settle(t, rounds: 6);
      await _snap(t, key, dev, '60-sounds-list');
      final first = find.byWidgetPredicate((w) => w.key is Key && '${w.key}'.contains("[<'sound-") && w is InkWell);
      await t.tap(first.first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 500));
      await _snap(t, key, dev, '61-sounds-playing');

      // ---- Quran: printed 15-line pages, modes list, quiz, flashcards
      final qstore = (await t.runAsync(() => makeStore()))!;
      qstore.layout = PageLayout.parse(File('assets/data/page-lines.json').readAsStringSync());
      final qplayer = RecitationController(engine: FakeEngine(), data: qstore.data);
      for (final pg in <int>[1, 2, 50, 604]) {
        await show(ReaderPage(store: qstore, player: qplayer, config: RemoteConfig.defaults(), startPage: pg));
        await _snap(t, key, dev, '7${pg == 1 ? 0 : pg == 2 ? 1 : pg == 50 ? 2 : 3}-quran-page-$pg');
      }
      await show(QuranModesPage(store: qstore));
      await _snap(t, key, dev, '74-quran-modes');
      await t.tap(find.byKey(const ValueKey('mode-quiz')));
      await _settle(t);
      await _snap(t, key, dev, '75-quran-quiz');
      await show(SuraQuizPage(store: qstore));
      await t.tap(find.byKey(const ValueKey('opt-0')), warnIfMissed: false);
      await _settle(t, rounds: 4);
      await _snap(t, key, dev, '76-quran-quiz-answered');
      await show(FlashcardsPage(store: qstore));
      await _snap(t, key, dev, '77-quran-card-front');
      await t.tap(find.byKey(const ValueKey('flash-card')));
      await _settle(t, rounds: 4);
      await _snap(t, key, dev, '78-quran-card-back');
    });
  }
}
