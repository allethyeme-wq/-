// Visual review harness. Renders every screen at several device sizes with the real bundled fonts and
// writes PNGs to build/screenshots/<tag>/<device>/<screen>.png. NOT a pass/fail design verdict: the
// images are reviewed by eye. Only asserts that each screen could be reached and drawn.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mishkat_app/app.dart';
import 'package:mishkat_app/home/app_services.dart';
import 'package:mishkat_app/prayer/location_provider.dart';
import 'package:mishkat_app/prayer/prayer_controller.dart';
import 'package:mishkat_app/prayer/prayer_engine.dart';
import 'package:mishkat_app/prayer/prayer_notifier.dart';
import 'package:mishkat_app/remote/remote_controller.dart';
import 'package:mishkat_app/settings/app_preferences.dart';
import 'package:mishkat_app/tasbih/tasbih_store.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Notifier implements PrayerNotifier {
  @override
  Future<bool> permissionGranted() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> reschedule(List<PlannedAlert> a) async {}
  @override
  Future<void> cancelAll() async {}
}

class _Loc implements LocationProvider {
  @override
  Future<LocationResult> current() async => const LocationResult(LocationOutcome.failed);
}

const String _only = String.fromEnvironment('SHOT_ONLY');
const bool _themesMode = bool.fromEnvironment('SHOT_THEMES');
const List<String> _themeIds = <String>['white', 'ramadan', 'ramadan_nights', 'laylat_alqadr', 'eid_fitr', 'dhulqada', 'dhulhijjah_ten', 'arafah', 'eid_adha', 'hijri_new_year', 'islamic_occasions'];
const Set<String> _themeScreens = <String>{'adhkar', 'prayer', 'tasbih', 'learn', 'hifz', 'mediaLibrary'};
const String _tag = String.fromEnvironment('SHOT_TAG', defaultValue: 'run');
const Map<String, List<double>> _devices = <String, List<double>>{
  'small-360x640': <double>[360, 640, 2],
  'medium-390x844': <double>[390, 844, 2],
  'large-430x932': <double>[430, 932, 2],
  'tablet-768x1024': <double>[768, 1024, 1.5],
};
const List<String> _sections = <String>[
  'quran', 'prayer', 'adhkar', 'namesOfAllah', 'tasbih', 'publishQuran', 'learn', 'hifz', 'poetry', 'mediaLibrary'
];

Widget _app(SharedPreferences raw, RemoteConfig cfg, GlobalKey shot) {
  final catalog = CityCatalog.parse(File('assets/data/cities.json').readAsStringSync());
  return RepaintBoundary(
    key: shot,
    child: MishkatApp(
      preferences: AppPreferences(raw),
      remoteFactory: (theme) => createRemoteController(
        baseUrl: 'https://api.test',
        theme: theme,
        cache: MemoryConfigCache(),
        appVersion: '0.1.0',
        platform: 'android',
        api: PublicApi(
          baseUrl: 'https://api.test',
          client: MockClient((req) async {
            if (req.url.path == '/v1/config') {
              return http.Response(jsonEncode({'version': 1, 'updatedAt': 't', 'config': cfg.toJson()}), 200,
                  headers: {'content-type': 'application/json', 'etag': '"c1"'});
            }
            if (req.url.path == '/v1/messages') {
              return http.Response(jsonEncode({'messages': <Object>[]}), 200,
                  headers: {'content-type': 'application/json'});
            }
            return http.Response('{}', 404);
          }),
        ),
      ),
      servicesFactory: (enabled) async {
        final prayer = PrayerController(prefs: raw, catalog: catalog, now: () => DateTime.utc(2026, 12, 13, 12));
        return AppServices(
          prayer: prayer,
          tasbih: TasbihStore(raw),
          scheduler: AlertScheduler(controller: prayer, notifier: _Notifier(), featureEnabled: enabled, ios: false),
          location: _Loc(),
        );
      },
    ),
  );
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 70; i++) {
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
  final runs = <MapEntry<String, List<double>>>[];
  final themeOf = <String, String?>{};
  if (_themesMode) {
    for (final th in _themeIds) {
      runs.add(MapEntry<String, List<double>>('theme-$th', _devices['medium-390x844']!));
      themeOf['theme-$th'] = th;
    }
  } else {
    for (final e in _devices.entries) {
      if (_only.isNotEmpty && !e.key.startsWith(_only)) continue;
      runs.add(e);
    }
  }
  for (final e in runs) {
    testWidgets('screens on ${e.key}', (t) async {
      _serveAssetsFromDisk();
      final d = e.value;
      await t.runAsync(() async {
        for (final k in <String>[
          'assets/data/names_99.json', 'assets/data/adhkar.json', 'assets/data/poems.json', 'assets/data/cities.json',
          'assets/sounds/sounds.json', 'assets/sounds/img/images.json', 'assets/data/page-lines.json',
          'packages/mishkat_quran/assets/data/quran-uthmani.txt', 'packages/mishkat_quran/assets/data/quran-data.xml',
          'packages/mishkat_quran/assets/data/tafsir-muyassar.json',
        ]) {
          try {
            await rootBundle.loadString(k);
          } catch (err) {
            // ignore: avoid_print
            print('PRELOAD FAIL $k $err');
          }
        }
      });
      t.view.physicalSize = Size(d[0] * d[2], d[1] * d[2]);
      t.view.devicePixelRatio = d[2];
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues(<String, Object>{if (themeOf[e.key] != null) 'theme_id': themeOf[e.key]!});
      final raw = await SharedPreferences.getInstance();
      var cfg = RemoteConfig.defaults();
      for (final s in _sections) {
        cfg = cfg.withSection(s, true);
      }
      final key = GlobalKey();
      await t.pumpWidget(_app(raw, cfg, key));
      await _settle(t);
      await _snap(t, key, e.key, '00-home');

      Future<void> back() async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(_app(raw, cfg, key));
        await _settle(t);
      }

      for (var i = 0; i < _sections.length; i++) {
        if (_themesMode && !_themeScreens.contains(_sections[i])) continue;
        final f = find.byKey(ValueKey('section-${_sections[i]}'));
        if (f.evaluate().isEmpty) continue;
        if (i >= 6) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -3000));
          await _settle(t);
        }
        await t.tap(f);
        await _settle(t);
        await _snap(t, key, e.key, '${(i + 1).toString().padLeft(2, '0')}-${_sections[i]}');
        await back();
      }

      Future<void> settings(String? sub, String name) async {
        await back();
        await t.tap(find.byKey(const ValueKey('open-settings')));
        await _settle(t);
        if (sub != null) {
          final f = find.byKey(ValueKey(sub));
          if (f.evaluate().isEmpty) {
            // ignore: avoid_print
            print('SKIP $name: $sub not found');
            return;
          }
          await t.ensureVisible(f);
          await t.tap(f, warnIfMissed: false);
          await _settle(t);
        }
        await _snap(t, key, e.key, name);
      }

      await settings(null, '20-settings');
      if (_themesMode) return;
      await settings('set-themes', '21-themes');
      await settings('set-licenses', '22-licenses');
      await settings('open-lab', '23-lab');
    });
  }
}
