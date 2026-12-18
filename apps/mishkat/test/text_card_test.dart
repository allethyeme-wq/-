import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/publish/publish_page.dart';
import 'package:mishkat_app/publish/text_card.dart';

class _Sink implements PublishSink {
  final List<String> saved = <String>[];
  final List<int> sizes = <int>[];
  @override
  Future<String> save(Uint8List png, String name) async {
    saved.add(name);
    sizes.add(png.length);
    return '/x/$name';
  }

  @override
  Future<void> share(Uint8List png, String name, String text) async {
    saved.add('share:$name:$text');
    sizes.add(png.length);
  }

  @override
  Future<String> videoPath(String name) async => '/x/$name';
  @override
  Future<void> shareFile(String path, String mime, String text) async {}
}

void main() {
  // Placeholder strings only: no religious text is typed in tests.
  testWidgets('text card: attribution printed, range selection, real PNG saved/shared', (t) async {
    t.view.physicalSize = const Size(800, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sink = _Sink();
    final lines = <String>[for (var i = 1; i <= 6; i++) 'بيت $i'];
    await t.pumpWidget(MaterialApp(
        home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: TextCardSheet(lines: lines, attribution: 'شاعر — قصيدة', fileName: 'p.png', selectable: true, sink: sink)))));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('textcard-attribution')), findsOneWidget);
    expect(find.byKey(const ValueKey('textcard-line')), findsNWidgets(4));
    await t.tap(find.byKey(const ValueKey('tc-start-plus')));
    await t.pump();
    expect(find.text('بيت 2'), findsOneWidget);
    expect(find.text('بيت 1'), findsNothing);
    await t.tap(find.byKey(const ValueKey('tc-style-night')));
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.byKey(const ValueKey('tc-save')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pump();
    await t.runAsync(() async {
      await t.tap(find.byKey(const ValueKey('tc-share')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await t.pump();
    expect(sink.saved.first, 'p.png');
    expect(sink.saved.last, startsWith('share:p.png:شاعر'));
    expect(sink.sizes.every((s) => s > 1000), isTrue);
  });
}
