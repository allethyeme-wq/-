import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/publish/publish_page.dart';
import 'package:mishkat_app/publish/video_render.dart';
import 'package:mishkat_app/ui/live_backgrounds.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

class _Sink implements PublishSink {
  final List<String> saved = <String>[];
  final List<String> shared = <String>[];
  Uint8List? last;
  final List<String> files = <String>[];
  @override
  Future<String> videoPath(String name) async => '/tmp/$name';
  @override
  Future<void> shareFile(String path, String mime, String text) async => files.add('$path|$mime');
  @override
  Future<String> save(Uint8List png, String name) async {
    saved.add(name);
    last = png;
    return '/tmp/$name';
  }

  @override
  Future<void> share(Uint8List png, String name, String text) async {
    shared.add('$name|$text');
    last = png;
  }
}

class _FakeEncoder implements VideoEncoder {
  bool begun = false;
  int frames = 0, audio = 0, badSize = 0;
  bool audioSilent = true;
  String _path = '';
  int _w = 0, _h = 0, firstFrameInk = -1, midFrameInk = 0;
  int _ink(Uint8List f) {
    var n = 0;
    for (var i = 0; i < f.length; i += 4) {
      if (f[i] < 128) n++;
    }
    return n;
  }

  @override
  Future<void> begin({required int width, required int height, required int fps, required String path}) async {
    begun = true;
    _path = path;
    _w = width;
    _h = height;
  }

  @override
  Future<void> addFrame(Uint8List rgba) async {
    if (rgba.length != _w * _h * 4) badSize++;
    if (frames == 0) firstFrameInk = _ink(rgba);
    if (frames == 5) midFrameInk = _ink(rgba);
    frames++;
  }

  @override
  Future<void> addAudio(Uint8List pcm) async {
    audio++;
    if (pcm.any((b) => b != 0)) audioSilent = false;
  }

  @override
  Future<String> finish() async => _path;
}

(QuranData, Tafsir) _load() {
  const dir = '../../packages/quran/assets/data/';
  return (
    QuranData.parse(File('${dir}quran-uthmani.txt').readAsStringSync(), File('${dir}quran-data.xml').readAsStringSync()),
    Tafsir.parse(File('${dir}tafsir-muyassar.json').readAsStringSync()),
  );
}

void main() {
  final loaded = _load();
  final data = loaded.$1;

  test('range validation and exact Tanzil text', () {
    expect(validateRange(data, 1, 1, 7), isNull);
    expect(validateRange(data, 1, 1, 8), isNotNull);
    expect(validateRange(data, 2, 1, 8), contains('الحد الأقصى'));
    expect(validateRange(data, 115, 1, 1), isNotNull);
    expect(validateRange(data, 1, 3, 2), isNotNull);
    // Compare against the file line itself, never hand-typed text.
    final line = File('../../packages/quran/assets/data/quran-uthmani.txt')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('112|1|'));
    expect(rangeText(data, 112, 1, 1), line.split('|')[2]);
    expect(rangeText(data, 112, 1, 2), startsWith(line.split('|')[2]));
  });

  Widget app(RemoteConfig cfg, _Sink sink) => MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: PublishPage(config: cfg, sink: sink, loader: () async => loaded)),
      );

  testWidgets('renders card, saves and shares a real PNG', (t) async {
    t.view.physicalSize = const Size(800, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sink = _Sink();
    await t.pumpWidget(app(RemoteConfig.defaults(), sink));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('card-text')), findsOneWidget);
    expect((t.widget<Text>(find.byKey(const ValueKey('card-text')))).data, data.ayah(1, 1)!.text);
    await t.tap(find.byKey(const ValueKey('style-green')));
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.byKey(const ValueKey('pub-save')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pump();
    expect(sink.saved, <String>['ayah-1-1-1.png']);
    expect(sink.last!.sublist(0, 8), <int>[137, 80, 78, 71, 13, 10, 26, 10]);
    expect(sink.last!.length, greaterThan(1000));
    await t.runAsync(() async {
      await t.tap(find.byKey(const ValueKey('pub-share')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    expect(sink.shared.single, contains('سورة'));
  });

  testWidgets('too many verses blocks export; dashboard hides buttons; video note is honest', (t) async {
    t.view.physicalSize = const Size(800, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sink = _Sink();
    await t.pumpWidget(app(RemoteConfig.defaults().withButton('publish.share', false), sink));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('pub-share')), findsNothing);
    expect(find.byKey(const ValueKey('pub-save')), findsOneWidget);
    t.widget<DropdownButton<int>>(find.byKey(const ValueKey('pub-sura'))).onChanged!(2);
    await t.pumpAndSettle();
    for (var i = 0; i < 8; i++) {
      await t.tap(find.byKey(const ValueKey('to-plus')));
      await t.pump();
    }
    expect(find.byKey(const ValueKey('pub-error')), findsOneWidget);
    expect(t.widget<FilledButton>(find.byKey(const ValueKey('pub-save'))).onPressed, isNull);
    expect(find.byKey(const ValueKey('pub-video-note')), findsOneWidget);
  });

  test('timeline follows recitation clip durations and is contiguous', () {
    final plan = buildPlan(data, 112, 1, 4, clipDurations: <int, Duration>{
      1: const Duration(seconds: 5), 2: const Duration(seconds: 4), 3: const Duration(milliseconds: 6500)});
    expect(plan.segments.length, 4);
    expect(plan.segments[0].duration, const Duration(seconds: 5));
    expect(plan.segments[1].start, const Duration(seconds: 5));
    expect(plan.segments[2].start, const Duration(seconds: 9));
    expect(plan.segments[3].start, const Duration(milliseconds: 15500));
    expect(plan.segments[3].duration, greaterThanOrEqualTo(const Duration(seconds: 3))); // estimated
    expect(plan.at(const Duration(seconds: 6))!.aya, 2);
    expect(plan.at(plan.total), isNull);
    for (final s in plan.segments) {
      expect(s.text, data.ayah(112, s.aya)!.text);
    }
  });

  test('renderVideo feeds the encoder every frame with correct size, silent audio, and progress', () async {
    final plan = buildPlan(data, 112, 1, 2, clipDurations: <int, Duration>{
      1: const Duration(seconds: 1), 2: const Duration(seconds: 1)});
    final enc = _FakeEncoder();
    final progress = <double>[];
    final out = await renderVideo(
        plan: plan, encoder: enc, path: '/tmp/x.mp4', style: kCardStyles.first,
        width: 64, height: 96, fps: 10, onProgress: progress.add);
    expect(out, '/tmp/x.mp4');
    expect(enc.begun, isTrue);
    expect(enc.frames, plan.frameCount(10)); // 20
    expect(enc.frames, 20);
    expect(enc.badSize, 0);
    expect(enc.audio, 20);
    expect(enc.audioSilent, isTrue);
    expect(progress.last, 1.0);
    // The first frame is faded out at t=0 (blank background), a middle frame has text pixels.
    expect(enc.firstFrameInk, lessThan(enc.midFrameInk));
  });

  test('cancel stops rendering', () async {
    final plan = buildPlan(data, 112, 1, 1, clipDurations: <int, Duration>{1: const Duration(seconds: 2)});
    var n = 0;
    expect(
        () => renderVideo(plan: plan, encoder: _FakeEncoder(), path: 'p', style: kCardStyles.first,
            width: 32, height: 32, fps: 10, cancelled: () => ++n > 3),
        throwsA(isA<StateError>()));
  });

  testWidgets('video button runs end to end with a fake encoder and shares the file', (t) async {
    t.view.physicalSize = const Size(800, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sink = _Sink();
    final enc = _FakeEncoder();
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: PublishPage(
                config: RemoteConfig.defaults(),
                sink: sink,
                loader: () async => loaded,
                encoderFactory: () => enc,
                clipDurations: (s, f, to) async => <int, Duration>{1: const Duration(milliseconds: 300)}))));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.byKey(const ValueKey('pub-video')));
      await Future<void>.delayed(const Duration(seconds: 6));
    });
    await t.pump();
    expect(enc.frames, greaterThan(0));
    expect(sink.files.single, '/tmp/ayah-1-1-1.mp4|video/mp4');
  });

  testWidgets('video button follows dashboard flags', (t) async {
    t.view.physicalSize = const Size(800, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final cfg = RemoteConfig.defaults().withFeature('videoCreation', false);
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: PublishPage(config: cfg, sink: _Sink(), loader: () async => loaded, encoderFactory: _FakeEncoder.new))));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('pub-video')), findsNothing);
    final cfg2 = RemoteConfig.defaults().withButton('publish.create', false);
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: PublishPage(config: cfg2, sink: _Sink(), loader: () async => loaded, encoderFactory: _FakeEncoder.new))));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('pub-video')), findsNothing);
  });

  test('live scene keeps frame count and audio identical to no scene', () async {
    final plan = buildPlan(data, 112, 1, 2, clipDurations: <int, Duration>{
      1: const Duration(seconds: 1), 2: const Duration(seconds: 1)});
    final a = _FakeEncoder(), b = _FakeEncoder();
    await renderVideo(plan: plan, encoder: a, path: 'a', style: kCardStyles.first, width: 64, height: 96, fps: 10);
    await renderVideo(plan: plan, encoder: b, path: 'b', style: kCardStyles.first, width: 64, height: 96, fps: 10, scene: LiveScene.waves);
    expect(b.frames, a.frames);
    expect(b.audio, a.audio);
    expect(b.badSize, 0);
    expect(b.audioSilent, a.audioSilent);
  });

  test('every live scene paints deterministically and changes over time', () async {
    Future<Uint8List> shot(LiveScene s, double t) async {
      final rec = ui.PictureRecorder();
      paintLiveScene(Canvas(rec), const Size(48, 64), s, t);
      final img = await rec.endRecording().toImage(48, 64);
      return (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    }

    for (final s in LiveScene.values) {
      final a = await shot(s, 3.0), a2 = await shot(s, 3.0), b = await shot(s, 9.5);
      expect(a, a2, reason: '${s.name} deterministic');
      expect(a.any((v) => v != 0), isTrue, reason: '${s.name} paints');
      expect(a, isNot(b), reason: '${s.name} moves');
    }
  });
}
