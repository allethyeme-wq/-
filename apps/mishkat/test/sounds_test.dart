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
  @override
  Future<void> dispose() async {}
}

void main() {
  test('every catalogued sound has a licence, an author, a source and a real file', () {
    final items = parseSounds(File('assets/sounds/sounds.json').readAsStringSync());
    expect(items.length, greaterThanOrEqualTo(10));
    for (final s in items) {
      expect(s.license.toUpperCase(), isNot(contains('NC')));
      expect(s.author, isNotEmpty);
      expect(s.source, startsWith('https://'));
      expect(File('assets/sounds/${s.file.split('/').last}').existsSync(), isTrue, reason: s.id);
    }
  });

  testWidgets('plays and stops a sound; shows credit', (t) async {
    final fake = _FakePlayer();
    final items = parseSounds(File('assets/sounds/sounds.json').readAsStringSync());
    await t.pumpWidget(MaterialApp(
        home: SoundsPage(config: RemoteConfig.defaults(), player: fake, loader: () async => items)));
    await t.pumpAndSettle();
    final id = items.first.id;
    expect(find.byKey(Key('credit-$id')), findsOneWidget);
    await t.tap(find.byKey(Key('sound-$id')));
    await t.pump();
    expect(fake.log.single, startsWith('play assets/sounds/'));
    await t.tap(find.byKey(Key('sound-$id')));
    await t.pump();
    expect(fake.log.last, 'stop');
  });
}
