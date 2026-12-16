import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/sounds/sounds_page.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

class _FakePlayer implements SoundPlayer {
  final List<String> log = <String>[];
  @override
  Future<void> play(String p) async => log.add('play $p');
  @override
  Future<void> stop() async => log.add('stop');
  double vol = -1;
  @override
  Future<void> setVolume(double v) async => vol = v;
  @override
  Future<void> dispose() async {}
}

void main() {
  test('every catalogued sound has a licence, an author, a source and a real file', () {
    final items = parseSounds(File('assets/sounds/sounds.json').readAsStringSync());
    expect(items.length, greaterThanOrEqualTo(20));
    for (final s in items) {
      expect(s.license.toUpperCase(), isNot(contains('NC')));
      expect(s.author, isNotEmpty);
      expect(s.source, startsWith('https://'));
      expect(File('assets/sounds/${s.file.split('/').last}').existsSync(), isTrue, reason: s.id);
    }
  });

  test('every category photo has licence, author, source and a real file', () {
    final m = jsonDecode(File('assets/sounds/img/images.json').readAsStringSync()) as Map<String, dynamic>;
    final items = m['items'] as List<dynamic>;
    expect(items.length, greaterThanOrEqualTo(12));
    final sounds = parseSounds(File('assets/sounds/sounds.json').readAsStringSync());
    for (final c in sounds.map((s) => s.category).toSet()) {
      expect(items.any((e) => (e as Map<String, dynamic>)['category'] == c), isTrue, reason: 'no photo for $c');
    }
    for (final e in items) {
      final x = e as Map<String, dynamic>;
      expect((x['license'] as String).toUpperCase(), isNot(contains('NC')));
      expect(x['author'], isNotEmpty);
      expect(File('assets/sounds/img/${(x['file'] as String).split('/').last}').existsSync(), isTrue);
    }
  });

  testWidgets('plays and stops a sound; shows credit', (t) async {
    final fake = _FakePlayer();
    final items = parseSounds(File('assets/sounds/sounds.json').readAsStringSync());
    await t.pumpWidget(MaterialApp(
        home: SoundsPage(config: RemoteConfig.defaults(), player: fake, loader: () async => items)));
    await t.pumpAndSettle();
    final id = items.first.id;
    await t.scrollUntilVisible(find.byKey(Key('sound-$id')), 100, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(Key('credit-$id')), findsOneWidget);
    await t.tap(find.byKey(Key('sound-$id')));
    await t.pump();
    expect(fake.log.single, startsWith('play assets/sounds/'));
    await t.tap(find.byKey(Key('sound-$id')));
    await t.pump();
    expect(fake.log.last, 'stop');
  });
  testWidgets('bar: volume, next, toggle', (t) async {
    final fake = _FakePlayer();
    final items = parseSounds(File('assets/sounds/sounds.json').readAsStringSync());
    await t.pumpWidget(MaterialApp(
        home: SoundsPage(config: RemoteConfig.defaults(), player: fake, loader: () async => items)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key('sound-${items.first.id}')));
    await t.pump(const Duration(milliseconds: 400)); // the equalizer animates forever: no pumpAndSettle
    expect(find.byKey(const Key('sound-bar')), findsOneWidget);
    await t.tap(find.byKey(const Key('sound-prev')));
    await t.pump();
    expect(fake.log.where((e) => e.startsWith('play')).length, 2);
    await t.drag(find.byKey(const Key('sound-volume')), const Offset(-60, 0));
    await t.pump();
    expect(fake.vol, lessThan(0.8));
    await t.tap(find.byKey(const Key('sound-toggle')));
    await t.pump();
    expect(fake.log.last, 'stop');
  });
  testWidgets('sleep timer stops playback; category filter narrows the list', (t) async {
    final fake = _FakePlayer();
    final items = parseSounds(File('assets/sounds/sounds.json').readAsStringSync());
    await t.pumpWidget(MaterialApp(home: SoundsPage(config: RemoteConfig.defaults(), player: fake, loader: () async => items)));
    await t.pumpAndSettle();
    final cat = items.first.category;
    final other = items.firstWhere((e) => e.category != cat);
    await t.tap(find.byKey(Key('filter-$cat')));
    await t.pumpAndSettle();
    expect(find.byKey(Key('cat-$cat')), findsOneWidget);
    expect(find.byKey(Key('cat-${other.category}')), findsNothing);
    await t.tap(find.byKey(Key('filter-all')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key('sound-${items.first.id}')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(const Key('sound-timer')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('إيقاف بعد 15 دقيقة'));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('sleep-label')), findsOneWidget);
    await t.pump(const Duration(minutes: 16));
    expect(fake.log.last, 'stop');
    expect(find.byKey(const Key('sleep-label')), findsNothing);
  });
}
