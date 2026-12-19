// Visual evidence for the live backgrounds: each scene at three moments, and verse cards over each scene.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/publish/publish_page.dart';
import 'package:mishkat_app/ui/live_backgrounds.dart';

const String _tag = String.fromEnvironment('SHOT_TAG', defaultValue: 'run');

void _write(String name, List<int> bytes) {
  final f = File('build/screenshots/$_tag/live/$name.png');
  f.createSync(recursive: true);
  f.writeAsBytesSync(bytes);
}

Future<void> _loadFont(String family, String path) async {
  final l = FontLoader(family)..addFont(Future<ByteData>.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await l.load();
}

void main() {
  test('scene contact sheets (3 moments each)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const w = 270, h = 480;
    for (final s in LiveScene.values) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      for (var i = 0; i < 3; i++) {
        c.save();
        c.translate(i * (w + 6).toDouble(), 0);
        c.clipRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
        paintLiveScene(c, Size(w.toDouble(), h.toDouble()), s, <double>[1.0, 5.5, 11.0][i]);
        c.restore();
      }
      final img = await rec.endRecording().toImage(w * 3 + 12, h);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      _write('scene-${s.name}', d!.buffer.asUint8List());
    }
  });

  testWidgets('verse cards over every scene', (t) async {
    await t.runAsync(() => _loadFont('KFGQPCHafs', '../../packages/quran/assets/data/UthmanicHafs.ttf'));
    await t.runAsync(() => _loadFont('packages/mishkat_quran/KFGQPCHafs', '../../packages/quran/assets/data/UthmanicHafs.ttf'));
    final verse = File('../../packages/quran/assets/data/quran-uthmani.txt')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('112|3|'))
        .split('|')[2];
    t.view.physicalSize = const Size(1500, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
                body: RepaintBoundary(
                    key: key,
                    child: Wrap(spacing: 6, runSpacing: 6, children: <Widget>[
                      for (final s in LiveScene.values)
                        SizedBox(
                            width: 360,
                            height: 240,
                            child: FittedBox(
                                child: VerseCard(text: verse, reference: 'الإخلاص ٣', style: kCardStyles.first, scene: s))),
                    ]))))));
    await t.pump(const Duration(milliseconds: 800));
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      _write('verse-cards', (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  });
}
