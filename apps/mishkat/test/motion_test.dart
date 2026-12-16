import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/poetry/poetry_page.dart';
import 'package:mishkat_app/adhkar/adhkar_page.dart';
import 'package:mishkat_app/ui/mishkat_ui.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Real interaction/motion checks (frames pumped one by one), not static snapshots.
void main() {
  testWidgets('press card: shrinks while held, springs back and fires onTap on release', (t) async {
    var taps = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 200, height: 80, child: PressCard(key: const Key('pc'), onTap: () => taps++, child: const Center(child: Text('x'))))))));
    double scale() => t.widget<AnimatedScale>(find.descendant(of: find.byKey(const Key('pc')), matching: find.byType(AnimatedScale)).first).scale;
    expect(scale(), 1);
    final g = await t.startGesture(t.getCenter(find.byKey(const Key('pc'))));
    await t.pump(const Duration(milliseconds: 120));
    expect(scale(), lessThan(1), reason: 'card must give press feedback');
    await g.up();
    await t.pump(const Duration(milliseconds: 400));
    expect(scale(), 1);
    expect(taps, 1);
  });

  testWidgets('opening and leaving a poem animates (fade + slide), list stays underneath, back returns', (t) async {
    final poems = parsePoems(File('assets/data/poems.json').readAsStringSync());
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(MaterialApp(
        home: Directionality(textDirection: TextDirection.rtl, child: PoetryPage(prefs: prefs, config: RemoteConfig.defaults(), loader: () async => poems, share: (s) async {}))));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key('poem-${poems.first.id}')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // mid-transition: the new page exists but is not fully opaque yet
    expect(find.byKey(const Key('poem-fav')), findsOneWidget);
    final mid = t.widgetList<FadeTransition>(find.byType(FadeTransition)).map((e) => e.opacity.value).where((v) => v > 0 && v < 1);
    expect(mid, isNotEmpty, reason: 'page opening must be animated, not a hard cut');
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(Key('poem-${poems.first.id}')), findsWidgets);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('poem-fav')), findsNothing);
    expect(find.byKey(Key('poem-${poems.first.id}')), findsOneWidget);
  });

  testWidgets('source box expands smoothly (height grows over frames) and collapses', (t) async {
    const d = Dhikr(id: 'm1', text: 'نص', count: 1, source: 'Source text', takhrij: 'x', grade: 'صحيح');
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: SourceBox(key: ValueKey('src-m1'), d: d)))));
    double h() => t.getSize(find.byKey(const ValueKey('src-m1'))).height;
    final closed = h();
    await t.tap(find.byKey(const ValueKey('src-toggle-m1')));
    await t.pump(const Duration(milliseconds: 60));
    final part = h();
    await t.pump(const Duration(milliseconds: 400));
    final open = h();
    expect(part, greaterThanOrEqualTo(closed));
    expect(part, lessThan(open), reason: 'height must animate');
    expect(find.text('Source text'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('src-toggle-m1')));
    await t.pump(const Duration(milliseconds: 16));
    await t.pump(const Duration(milliseconds: 400));
    expect(h(), closed);
  });
}
