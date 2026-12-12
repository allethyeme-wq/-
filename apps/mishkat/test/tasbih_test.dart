import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mishkat_app/tasbih/tasbih_page.dart';
import 'package:mishkat_app/tasbih/tasbih_store.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<TasbihStore> make([Map<String, Object> init = const {}, DateTime Function()? now]) async {
  SharedPreferences.setMockInitialValues(init);
  return TasbihStore(await SharedPreferences.getInstance(), now: now);
}

void main() {
  group('TasbihStore', () {
    test('counts, completes a round at the target, then restarts', () async {
      final s = await make();
      await s.setTarget(3);
      expect(await s.tap(), isFalse);
      expect(await s.tap(), isFalse);
      expect(await s.tap(), isTrue);
      expect(s.count, 3);
      expect(s.rounds, 1);
      expect(await s.tap(), isFalse); // new round starts at 1
      expect(s.count, 1);
      expect(s.total, 4);
    });

    test('free counting (target 0) never completes', () async {
      final s = await make();
      await s.setTarget(0);
      for (var i = 0; i < 150; i++) {
        expect(await s.tap(), isFalse);
      }
      expect(s.count, 150);
      expect(s.rounds, 0);
    });

    test('progress, stats, goal and saved adhkar survive a restart', () async {
      var now = DateTime(2026, 12, 13, 10);
      final s = await make({}, () => now);
      await s.setTarget(100);
      await s.setDailyGoal(5);
      for (var i = 0; i < 4; i++) {
        await s.tap();
      }
      await s.addDhikr('ذكر تجريبي');
      await s.select('ذكر تجريبي');
      await s.setVibrate(false);
      final prefs = await SharedPreferences.getInstance();
      final s2 = TasbihStore(prefs, now: () => now);
      expect(s2.count, 4);
      expect(s2.today, 4);
      expect(s2.total, 4);
      expect(s2.target, 100);
      expect(s2.dailyGoal, 5);
      expect(s2.dailyGoalReached, isFalse);
      expect(s2.saved, ['ذكر تجريبي']);
      expect(s2.active, 'ذكر تجريبي');
      expect(s2.vibrate, isFalse);
      await s2.tap();
      expect(s2.dailyGoalReached, isTrue);
      now = now.add(const Duration(days: 1));
      expect(s2.today, 0); // new day
      expect(s2.week, 5);
      expect(s2.total, 5);
    });

    test('week sums only the last 7 days', () async {
      var now = DateTime(2026, 12, 1);
      final s = await make({}, () => now);
      await s.setTarget(0);
      await s.tap(); // Dec 1
      now = DateTime(2026, 12, 7);
      await s.tap(); // Dec 7
      expect(s.week, 2); // Dec 1..7 inclusive window
      now = DateTime(2026, 12, 8);
      expect(s.week, 1); // Dec 1 dropped
    });

    test('reset clears the count but keeps statistics', () async {
      final s = await make();
      await s.tap();
      await s.tap();
      await s.reset();
      expect(s.count, 0);
      expect(s.total, 2);
      expect(s.today, 2);
    });

    test('saved adhkar: validation, duplicates, removal clears selection', () async {
      final s = await make();
      expect(await s.addDhikr('   '), isFalse);
      expect(await s.addDhikr('أ' * 121), isFalse);
      expect(await s.addDhikr('ذكر'), isTrue);
      expect(await s.addDhikr('ذكر'), isFalse);
      await s.select('ذكر');
      await s.removeDhikr('ذكر');
      expect(s.saved, isEmpty);
      expect(s.active, isNull);
    });

    test('no religious text is bundled: the saved list starts empty', () async {
      expect((await make()).saved, isEmpty);
    });

    test('corrupt stored statistics do not crash', () async {
      final s = await make({'tasbih.days': 'not json'});
      expect(s.total, 0);
      await s.tap();
      expect(s.today, 1);
    });
  });

  group('TasbihPage', () {
    Future<List<String>> pumpPage(WidgetTester t, TasbihStore s, RemoteConfig cfg) async {
      final calls = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'HapticFeedback.vibrate') calls.add('${c.arguments}');
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await t.pumpWidget(MaterialApp(
        home: Directionality(textDirection: TextDirection.rtl, child: TasbihPage(store: s, config: cfg)),
      ));
      return calls;
    }

    testWidgets('tapping counts, updates stats and vibrates when enabled', (t) async {
      final s = (await t.runAsync(() => make()))!;
      final haptics = await pumpPage(t, s, RemoteConfig.defaults());
      await t.tap(find.byKey(const ValueKey('tasbih-tap')));
      await t.tap(find.byKey(const ValueKey('tasbih-tap')));
      await t.pump();
      expect(s.count, 2);
      expect(t.widget<Text>(find.byKey(const ValueKey('tasbih-count'))).data, '٢');
      expect(t.widget<Text>(find.byKey(const ValueKey('stat-today'))).data, '٢');
      expect(haptics.length, 2);
    });

    testWidgets('vibration off → no haptics', (t) async {
      final s = (await t.runAsync(() => make({'tasbih.vibrate': false})))!;
      final haptics = await pumpPage(t, s, RemoteConfig.defaults());
      await t.tap(find.byKey(const ValueKey('tasbih-tap')));
      await t.pump();
      expect(s.count, 1);
      expect(haptics, isEmpty);
    });

    testWidgets('reset works and is hidden when the dashboard hides the button', (t) async {
      final s = (await t.runAsync(() => make()))!;
      await pumpPage(t, s, RemoteConfig.defaults());
      await t.tap(find.byKey(const ValueKey('tasbih-tap')));
      await t.pump();
      await t.tap(find.byKey(const ValueKey('tasbih-reset')));
      await t.pump();
      expect(s.count, 0);

      await pumpPage(t, s, RemoteConfig.defaults().withButton('tasbih.reset', false));
      await t.pump();
      expect(find.byKey(const ValueKey('tasbih-reset')), findsNothing);
    });

    testWidgets('add a saved dhikr, select it and set a daily goal', (t) async {
      final s = (await t.runAsync(() => make()))!;
      await pumpPage(t, s, RemoteConfig.defaults());
      await t.scrollUntilVisible(find.byKey(const ValueKey('add-dhikr')), 200);
      await t.tap(find.byKey(const ValueKey('add-dhikr')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('dialog-field')), 'ذكري');
      await t.tap(find.byKey(const ValueKey('dialog-ok')));
      await t.pumpAndSettle();
      expect(s.saved, ['ذكري']);
      await t.tap(find.byKey(const ValueKey('dhikr-ذكري')));
      await t.pump();
      expect(s.active, 'ذكري');

      await t.scrollUntilVisible(find.byKey(const ValueKey('daily-goal')), -200);
      await t.tap(find.byKey(const ValueKey('daily-goal')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('dialog-field')), '50');
      await t.tap(find.byKey(const ValueKey('dialog-ok')));
      await t.pumpAndSettle();
      expect(s.dailyGoal, 50);
    });
  });
}
