import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'test_helpers.dart';

void main() {
  group('LiquidButton', () {
    testWidgets('calls onPressed when tapped', (tester) async {
      var taps = 0;
      await tester.pumpWidget(mishkatTestApp(LiquidButton(label: 'ابدأ', onPressed: () => taps++)));
      await tester.tap(find.text('ابدأ'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('does not fire while busy and shows a progress indicator', (tester) async {
      var taps = 0;
      await tester.pumpWidget(mishkatTestApp(
        LiquidButton(label: 'ابدأ', status: LiquidButtonStatus.busy, onPressed: () => taps++),
      ));
      await tester.tap(find.text('ابدأ'));
      await tester.pump();
      expect(taps, 0);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('success state shows a check icon', (tester) async {
      await tester.pumpWidget(mishkatTestApp(
        LiquidButton(label: 'تم', status: LiquidButtonStatus.success, onPressed: () {}),
      ));
      expect(find.byIcon(kIconRegistry[MishkatIconId.check]!), findsOneWidget);
    });

    testWidgets('renders under every theme', (tester) async {
      for (final spec in kBuiltInThemeSpecs) {
        await tester.pumpWidget(mishkatTestApp(
          LiquidButton(label: 'زر', icon: MishkatIconId.quran, onPressed: () {}),
          spec: spec,
        ));
        expect(find.text('زر'), findsOneWidget, reason: spec.id);
        expect(tester.takeException(), isNull, reason: spec.id);
      }
    });
  });

  group('MagneticSaveButton', () {
    testWidgets('toggles saved state through onChanged', (tester) async {
      var saved = false;
      await tester.pumpWidget(mishkatTestApp(
        StatefulBuilder(
          builder: (context, setState) => MagneticSaveButton(
            saved: saved,
            onChanged: (v) => setState(() => saved = v),
          ),
        ),
      ));
      await tester.tap(find.byType(MagneticSaveButton));
      await tester.pumpAndSettle();
      expect(saved, isTrue);
      await tester.tap(find.byType(MagneticSaveButton));
      await tester.pumpAndSettle();
      expect(saved, isFalse);
    });
  });

  group('HoldToConfirmButton', () {
    testWidgets('confirms only after the full hold time', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(mishkatTestApp(
        HoldToConfirmButton(label: 'احذف', holdDurationMs: 500, onConfirmed: () => confirmed++),
      ));
      final gesture = await tester.startGesture(tester.getCenter(find.byType(HoldToConfirmButton)));
      await tester.pump(); // first frame starts the animation clock
      await tester.pump(const Duration(milliseconds: 250));
      expect(confirmed, 0);
      await tester.pump(const Duration(milliseconds: 300));
      expect(confirmed, 1);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(confirmed, 1);
    });

    testWidgets('releasing early cancels and executes nothing', (tester) async {
      var confirmed = 0;
      var cancelled = 0;
      await tester.pumpWidget(mishkatTestApp(
        HoldToConfirmButton(
          label: 'احذف',
          holdDurationMs: 700,
          onConfirmed: () => confirmed++,
          onCancelled: () => cancelled++,
        ),
      ));
      final gesture = await tester.startGesture(tester.getCenter(find.byType(HoldToConfirmButton)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(confirmed, 0);
      expect(cancelled, 1);
    });

    testWidgets('a quick tap never confirms', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(mishkatTestApp(
        HoldToConfirmButton(label: 'احذف', onConfirmed: () => confirmed++),
      ));
      await tester.tap(find.byType(HoldToConfirmButton));
      await tester.pumpAndSettle();
      expect(confirmed, 0);
    });

    testWidgets('hold time is clamped to the safe range', (tester) async {
      var confirmed = 0;
      // 10 ms requested; the minimum allowed hold is 500 ms.
      await tester.pumpWidget(mishkatTestApp(
        HoldToConfirmButton(label: 'احذف', holdDurationMs: 10, onConfirmed: () => confirmed++),
      ));
      final gesture = await tester.startGesture(tester.getCenter(find.byType(HoldToConfirmButton)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(confirmed, 0, reason: 'a 10 ms request must be raised to the 500 ms minimum');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(confirmed, 0);
    });
  });

  group('SlideToConfirm', () {
    Widget host(VoidCallback onConfirmed) => mishkatTestApp(
          SizedBox(width: 300, child: SlideToConfirm(label: 'اسحب للتأكيد', onConfirmed: onConfirmed)),
        );

    testWidgets('a full slide confirms once', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(host(() => confirmed++));
      // Right-to-left: sliding to the left advances the thumb.
      await tester.drag(find.byType(SlideToConfirm), const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(confirmed, 1);
    });

    testWidgets('a short slide returns to the start without confirming', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(host(() => confirmed++));
      await tester.drag(find.byType(SlideToConfirm), const Offset(-60, 0));
      await tester.pumpAndSettle();
      expect(confirmed, 0);
    });
  });

  group('ElasticSlider', () {
    testWidgets('always shows the current value as text', (tester) async {
      await tester.pumpWidget(mishkatTestApp(
        SizedBox(width: 320, child: ElasticSlider(value: 0.5, label: 'الصوت', onChanged: (_) {})),
      ));
      expect(find.text('50%'), findsOneWidget);
    });
  });

  group('ShareBloomButton', () {
    testWidgets('triggers onShare and does not claim success itself', (tester) async {
      var shared = 0;
      await tester.pumpWidget(mishkatTestApp(ShareBloomButton(onShare: () => shared++)));
      await tester.tap(find.byType(ShareBloomButton));
      await tester.pumpAndSettle();
      expect(shared, 1);
      expect(find.byIcon(kIconRegistry[MishkatIconId.check]!), findsNothing);
    });
  });
}
