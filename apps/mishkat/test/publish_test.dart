import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/publish/publish_page.dart';
import 'package:mishkat_quran/mishkat_quran.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

class _Sink implements PublishSink {
  final List<String> saved = <String>[];
  final List<String> shared = <String>[];
  Uint8List? last;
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
    final sink = _Sink();
    await t.pumpWidget(app(RemoteConfig.defaults().withButton('publish.share', false), sink));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('pub-share')), findsNothing);
    expect(find.byKey(const ValueKey('pub-save')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('pub-sura')));
    await t.pumpAndSettle();
    await t.tap(find.text('2. ${data.sura(2).name}').last);
    await t.pumpAndSettle();
    for (var i = 0; i < 8; i++) {
      await t.tap(find.byKey(const ValueKey('to-plus')));
      await t.pump();
    }
    expect(find.byKey(const ValueKey('pub-error')), findsOneWidget);
    expect(t.widget<FilledButton>(find.byKey(const ValueKey('pub-save'))).onPressed, isNull);
    expect(find.byKey(const ValueKey('pub-video-note')), findsOneWidget);
  });
}
