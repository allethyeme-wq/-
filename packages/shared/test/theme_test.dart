import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_shared/mishkat_shared.dart';

void main() {
  group('built-in themes', () {
    test('white identity plus ten seasonal themes', () {
      expect(kBuiltInThemeSpecs.length, 11);
      expect(kBuiltInThemeSpecs.where((t) => t.isBase).length, 1);
      expect(kBuiltInThemeSpecs.first.id, kDefaultThemeId);
      expect(kDefaultThemeId, 'white');
      expect(kBuiltInThemeSpecs.map((t) => t.id).toSet().length, 11);
    });

    test('each theme builds a ThemeData carrying its own spec and primary colour', () {
      for (final spec in kBuiltInThemeSpecs) {
        final data = buildMishkatTheme(spec);
        expect(data.colorScheme.primary, spec.palette.primary, reason: spec.id);
        expect(data.scaffoldBackgroundColor, spec.palette.background, reason: spec.id);
        expect(data.extension<MishkatThemeExtension>()!.spec.id, spec.id);
      }
    });

    test('button templates differ between themes (not only colours)', () {
      final shapes = kBuiltInThemeSpecs.map((t) => t.button.shape).toSet();
      final fills = kBuiltInThemeSpecs.map((t) => t.button.fill).toSet();
      expect(shapes.length, greaterThanOrEqualTo(4));
      expect(fills.length, greaterThanOrEqualTo(4));
    });

    test('every button shape produces a ShapeBorder', () {
      for (final spec in kBuiltInThemeSpecs) {
        expect(mishkatButtonShape(spec.button), isA<ShapeBorder>(), reason: spec.id);
      }
    });
  });

  group('ThemeController', () {
    test('starts on the white identity', () {
      final c = ThemeController();
      expect(c.current.id, 'white');
      expect(c.enabledThemes.length, 11);
    });

    test('selects a known theme and notifies', () {
      final c = ThemeController();
      var notified = 0;
      c.addListener(() => notified++);
      expect(c.select('ramadan'), isTrue);
      expect(c.current.id, 'ramadan');
      expect(notified, 1);
    });

    test('rejects unknown theme ids', () {
      final c = ThemeController();
      expect(c.select('does_not_exist'), isFalse);
      expect(c.current.id, 'white');
    });

    test('developer can hide themes; white is always available', () {
      final c = ThemeController();
      c.applyRemoteEnabledIds(<String>['ramadan']);
      expect(c.enabledThemes.map((t) => t.id).toSet(), <String>{'white', 'ramadan'});
      expect(c.select('eid_fitr'), isFalse);
      expect(c.select('ramadan'), isTrue);
    });

    test('falls back to white when the active theme gets disabled', () {
      final c = ThemeController(initialId: 'arafah');
      expect(c.current.id, 'arafah');
      c.applyRemoteEnabledIds(<String>['ramadan']);
      expect(c.current.id, 'white');
    });

    test('resetToBase returns to white; null re-enables all', () {
      final c = ThemeController(initialId: 'eid_adha');
      c.resetToBase();
      expect(c.current.id, 'white');
      c.applyRemoteEnabledIds(<String>[]);
      expect(c.enabledThemes.length, 1);
      c.applyRemoteEnabledIds(null);
      expect(c.enabledThemes.length, 11);
    });

    test('disabled initial id falls back to white', () {
      final c = ThemeController(initialId: 'arafah', enabledIds: <String>['ramadan']);
      expect(c.current.id, 'white');
    });
  });

  test('palette lerp blends colours', () {
    final a = kBuiltInThemeSpecs.first.palette;
    final b = kBuiltInThemeSpecs[1].palette;
    expect(MishkatPalette.lerp(a, b, 0).primary, a.primary);
    expect(MishkatPalette.lerp(a, b, 1).primary, b.primary);
    expect(MishkatPalette.lerp(a, b, 0.5).primary, isNot(a.primary));
  });
}
