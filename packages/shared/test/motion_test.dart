import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

Future<MishkatMotion> _resolve(
  WidgetTester tester, {
  MotionSettings? settings,
  Map<String, int> overrides = const <String, int>{},
  bool osReduceMotion = false,
  bool withScope = true,
}) async {
  late MishkatMotion result;
  Widget probe = Builder(builder: (context) {
    result = MishkatMotion.of(context);
    return const SizedBox();
  });
  if (withScope) {
    probe = MishkatMotionScope(
      settings: settings ?? MotionSettings(),
      remoteOverridesMs: overrides,
      child: probe,
    );
  }
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: osReduceMotion),
        child: probe,
      ),
    ),
  );
  return result;
}

void main() {
  group('MotionRange', () {
    test('clamps remote overrides into the safe range', () {
      expect(kDurationButton.clamp(null), 220);
      expect(kDurationButton.clamp(10), 180);
      expect(kDurationButton.clamp(5000), 250);
      expect(kDurationButton.clamp(200), 200);
    });

    test('durations match the specification ranges', () {
      expect((kDurationMicro.minMs, kDurationMicro.maxMs), (120, 180));
      expect((kDurationButton.minMs, kDurationButton.maxMs), (180, 250));
      expect((kDurationPage.minMs, kDurationPage.maxMs), (220, 350));
      expect((kDurationOverlay.minMs, kDurationOverlay.maxMs), (200, 300));
      expect((kDurationCelebrate.minMs, kDurationCelebrate.maxMs), (300, 500));
    });
  });

  group('MishkatMotion', () {
    testWidgets('uses safe defaults when no scope is provided', (tester) async {
      final m = await _resolve(tester, withScope: false);
      expect(m.reduced, isFalse);
      expect(m.button, const Duration(milliseconds: 220));
    });

    testWidgets('normal level gives default durations', (tester) async {
      final m = await _resolve(tester);
      expect(m.micro, const Duration(milliseconds: 150));
      expect(m.page, const Duration(milliseconds: 280));
      expect(m.showDecorations, isTrue);
    });

    testWidgets('reduced level makes transitions instant and hides decorations', (tester) async {
      final m = await _resolve(tester, settings: MotionSettings(level: MotionLevel.reduced));
      expect(m.reduced, isTrue);
      expect(m.button, Duration.zero);
      expect(m.page, Duration.zero);
      expect(m.showDecorations, isFalse);
    });

    testWidgets('OS reduce-motion flag is respected', (tester) async {
      final m = await _resolve(tester, osReduceMotion: true);
      expect(m.reduced, isTrue);
      expect(m.overlay, Duration.zero);
    });

    testWidgets('remote overrides are clamped and cannot break the UI', (tester) async {
      final m = await _resolve(tester, overrides: <String, int>{'button': 9999, 'page': 1});
      expect(m.button, const Duration(milliseconds: 250));
      expect(m.page, const Duration(milliseconds: 220));
    });

    testWidgets('decorative effects can be switched off independently', (tester) async {
      final m = await _resolve(tester, settings: MotionSettings(decorativeEffects: false));
      expect(m.reduced, isFalse);
      expect(m.showDecorations, isFalse);
    });
  });
}
