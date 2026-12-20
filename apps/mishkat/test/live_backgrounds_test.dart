import 'package:mishkat_app/publish/publish_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/ui/live_backgrounds.dart';

void main() {
  group('motion', motionTests);
  cardRatioTest();
  testWidgets('LiveBackground renders a still frame without tickers under test', (t) async {
    await t.pumpWidget(const MaterialApp(home: SizedBox(width: 200, height: 300, child: LiveBackground(scene: LiveScene.rain))));
    await t.pumpAndSettle(); // would hang if a ticker were running
    expect(find.byType(LiveBackground), findsOneWidget);
  });

  testWidgets('animate:false stays still for every scene', (t) async {
    for (final s in LiveScene.values) {
      await t.pumpWidget(MaterialApp(home: SizedBox(width: 120, height: 160, child: LiveBackground(scene: s, animate: false))));
      await t.pumpAndSettle();
    }
  });

  test('every scene has an Arabic name', () {
    for (final s in LiveScene.values) {
      expect(kLiveSceneNames[s], isNotNull);
    }
  });
}

void motionTests() {
  Widget host({bool osReduced = false}) => MaterialApp(
      home: MediaQuery(
          data: MediaQueryData(disableAnimations: osReduced),
          child: const SizedBox(width: 120, height: 160, child: LiveBackground(scene: LiveScene.waves))));

  setUp(() {
    LiveBackgrounds.forceAnimateInTests = true;
    LiveBackgrounds.enabled.value = true;
  });
  tearDown(() {
    LiveBackgrounds.forceAnimateInTests = false;
    LiveBackgrounds.enabled.value = true;
  });

  testWidgets('animates when on: a frame is scheduled after the first pump', (t) async {
    await t.pumpWidget(host());
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(t.binding.hasScheduledFrame, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('switch off stops the ticker', (t) async {
    await t.pumpWidget(host());
    await t.pump();
    LiveBackgrounds.enabled.value = false;
    await t.pump();
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('OS reduce-motion (iOS/Android disableAnimations) keeps it still', (t) async {
    await t.pumpWidget(host(osReduced: true));
    await t.pump();
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
  });
}

void cardRatioTest() {
  testWidgets('scene verse card is 9:16 like the video', (t) async {
    t.view.physicalSize = const Size(800, 2600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: VerseCard(text: 'نص', reference: 'مرجع', style: kCardStyles.first, scene: LiveScene.rain)))));
    final s = t.getSize(find.byKey(const ValueKey('card-live-rain')));
    expect(s.width / s.height, closeTo(9 / 16, 0.001));
  });
}
