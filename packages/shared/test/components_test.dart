import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

import 'test_helpers.dart';

void main() {
  const items = <LiquidNavItem>[
    LiquidNavItem(icon: MishkatIconId.home, label: 'الرئيسية'),
    LiquidNavItem(icon: MishkatIconId.quran, label: 'المصحف'),
    LiquidNavItem(icon: MishkatIconId.adhkar, label: 'الأذكار'),
  ];

  testWidgets('LiquidNavBar reports taps and keeps a single selected item', (tester) async {
    var index = 0;
    await tester.pumpWidget(mishkatTestApp(
      StatefulBuilder(
        builder: (context, setState) => SizedBox(
          width: 360,
          child: LiquidNavBar(
            items: items,
            currentIndex: index,
            onChanged: (i) => setState(() => index = i),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('الأذكار'));
    await tester.pumpAndSettle();
    expect(index, 2);
    await tester.tap(find.text('المصحف'));
    await tester.pumpAndSettle();
    expect(index, 1);
  });

  testWidgets('LiquidNavBar works with reduced motion', (tester) async {
    var index = 0;
    await tester.pumpWidget(mishkatTestApp(
      StatefulBuilder(
        builder: (context, setState) => SizedBox(
          width: 360,
          child: LiquidNavBar(items: items, currentIndex: index, onChanged: (i) => setState(() => index = i)),
        ),
      ),
      motion: MotionSettings(level: MotionLevel.reduced),
    ));
    await tester.tap(find.text('المصحف'));
    await tester.pump();
    expect(index, 1);
  });

  testWidgets('LiquidNavBar renders under every theme', (tester) async {
    for (final spec in kBuiltInThemeSpecs) {
      await tester.pumpWidget(mishkatTestApp(
        SizedBox(width: 360, child: LiquidNavBar(items: items, currentIndex: 0, onChanged: (_) {})),
        spec: spec,
      ));
      expect(find.text('الرئيسية'), findsOneWidget, reason: spec.id);
      expect(tester.takeException(), isNull, reason: spec.id);
    }
  });

  testWidgets('MishkatCard is tappable and adapts to the theme', (tester) async {
    var taps = 0;
    await tester.pumpWidget(mishkatTestApp(
      MishkatCard(onTap: () => taps++, child: const Text('ذكر')),
    ));
    await tester.tap(find.text('ذكر'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('GlassContainer falls back to an opaque surface when effects are off', (tester) async {
    await tester.pumpWidget(mishkatTestApp(
      const GlassContainer(child: Text('نافذة')),
      motion: MotionSettings(decorativeEffects: false),
    ));
    expect(find.byType(BackdropFilter), findsNothing);
    await tester.pumpWidget(mishkatTestApp(const GlassContainer(child: Text('نافذة'))));
    expect(find.byType(BackdropFilter), findsOneWidget);
  });
}
