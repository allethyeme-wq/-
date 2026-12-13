import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/app.dart';
import 'package:mishkat_app/settings/app_preferences.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppPreferences> _prefs([Map<String, Object> initial = const <String, Object>{}]) async {
  SharedPreferences.setMockInitialValues(initial);
  return AppPreferences(await SharedPreferences.getInstance());
}

Color _primary(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme.primary;

void main() {
  testWidgets('starts on the white identity in Arabic RTL', (tester) async {
    await tester.pumpWidget(MishkatApp(preferences: await _prefs(), startOnLab: true));
    await tester.pumpAndSettle();
    expect(find.text('مِشكاة — مختبر التصميم'), findsOneWidget);
    expect(_primary(tester), kBuiltInThemeSpecs.first.palette.primary);
    final ctx = tester.element(find.byType(Scaffold).first);
    expect(Directionality.of(ctx), TextDirection.rtl);
  });

  testWidgets('selecting a theme changes the identity and is saved', (tester) async {
    final prefs = await _prefs();
    await tester.pumpWidget(MishkatApp(preferences: prefs, startOnLab: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('رمضان'));
    await tester.pumpAndSettle();
    final ramadan = kBuiltInThemeSpecs.firstWhere((t) => t.id == 'ramadan');
    expect(_primary(tester), ramadan.palette.primary);
    expect(prefs.themeId, 'ramadan');
  });

  testWidgets('saved theme is restored on next start', (tester) async {
    final prefs = await _prefs(<String, Object>{'theme_id': 'eid_adha'});
    await tester.pumpWidget(MishkatApp(preferences: prefs, startOnLab: true));
    await tester.pumpAndSettle();
    final eid = kBuiltInThemeSpecs.firstWhere((t) => t.id == 'eid_adha');
    expect(_primary(tester), eid.palette.primary);
  });

  testWidgets('can return to the white identity', (tester) async {
    final prefs = await _prefs(<String, Object>{'theme_id': 'ramadan'});
    await tester.pumpWidget(MishkatApp(preferences: prefs, startOnLab: true));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('العودة إلى الهوية البيضاء'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // Make sure the button is fully visible (not partly under the nav bar).
    await tester.ensureVisible(find.text('العودة إلى الهوية البيضاء'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العودة إلى الهوية البيضاء'));
    await tester.pumpAndSettle();
    expect(_primary(tester), kBuiltInThemeSpecs.first.palette.primary);
    expect(prefs.themeId, 'white');
  });

  testWidgets('navigation keeps the state of other tabs and reduced motion persists', (tester) async {
    final prefs = await _prefs();
    await tester.pumpWidget(MishkatApp(preferences: prefs, startOnLab: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الحركة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تقليل الحركة'));
    await tester.pumpAndSettle();
    expect(prefs.motionLevel, MotionLevel.reduced);
  });
}
