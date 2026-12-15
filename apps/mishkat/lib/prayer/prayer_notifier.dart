import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'prayer_controller.dart';
import 'prayer_engine.dart';

/// Device notification backend (replaceable in tests).
abstract class PrayerNotifier {
  Future<bool> permissionGranted();

  /// Asks the OS for notification permission; returns whether it was granted.
  Future<bool> requestPermission();

  /// Replaces every scheduled prayer reminder with [alerts].
  Future<void> reschedule(List<PlannedAlert> alerts);
  Future<void> cancelAll();
}

/// iOS keeps at most 64 pending local notifications; Android has no such cap.
int maxScheduled({required bool ios}) => ios ? 60 : 200;
int planDays({required bool ios}) => ios ? 7 : 14;

class LocalNotifier implements PrayerNotifier {
  final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _ensure() async {
    if (_ready) return;
    await _p.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ));
    _ready = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> permissionGranted() async {
    await _ensure();
    if (Platform.isAndroid) return await _android?.areNotificationsEnabled() ?? false;
    if (Platform.isIOS) {
      final o = await _ios?.checkPermissions();
      return o?.isEnabled ?? false;
    }
    return false;
  }

  @override
  Future<bool> requestPermission() async {
    await _ensure();
    if (Platform.isAndroid) {
      final ok = await _android?.requestNotificationsPermission() ?? false;
      await _android?.requestExactAlarmsPermission();
      return ok;
    }
    if (Platform.isIOS) {
      return await _ios?.requestPermissions(alert: true, badge: false, sound: true) ?? false;
    }
    return false;
  }

  @override
  Future<void> reschedule(List<PlannedAlert> alerts) async {
    await _ensure();
    await _cancelPrayerOnly();
    var exact = true;
    if (Platform.isAndroid) exact = await _android?.canScheduleExactNotifications() ?? false;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'prayer_times',
        'مواقيت الصلاة',
        channelDescription: 'تنبيهات دخول وقت الصلاة',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );
    for (final a in alerts) {
      await _p.zonedSchedule(
        a.id,
        a.title,
        a.body,
        tz.TZDateTime.from(a.atUtc, tz.UTC),
        details,
        androidScheduleMode:
            exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _ensure();
    await _cancelPrayerOnly();
  }

  /// Prayer alert ids are above 1e9; lower ids belong to other features (e.g. the memorisation reminder).
  Future<void> _cancelPrayerOnly() async {
    for (final r in await _p.pendingNotificationRequests()) {
      if (r.id >= 1000000000) await _p.cancel(r.id);
    }
  }
}

/// Keeps the OS schedule in step with the settings. Call [sync] on app start,
/// when the app returns to the foreground, and whenever city, method, school,
/// adjustments, high-latitude mode or alert choices change. It re-plans from
/// the city's own time zone, so a change of device time zone never moves a
/// prayer, and daylight-saving transitions are handled by the zone rules.
class AlertScheduler {
  AlertScheduler({
    required this.controller,
    required this.notifier,
    required this.featureEnabled,
    required this.ios,
  });

  final PrayerController controller;
  final PrayerNotifier notifier;
  final bool Function() featureEnabled;
  final bool ios;

  /// Number of reminders handed to the OS by the last sync.
  int lastScheduled = 0;
  String? lastNote;

  Future<void> sync() async {
    if (!featureEnabled()) {
      await notifier.cancelAll();
      lastScheduled = 0;
      lastNote = 'الميزة معطّلة من لوحة التحكم';
      return;
    }
    if (controller.alertsOn.isEmpty) {
      await notifier.cancelAll();
      lastScheduled = 0;
      lastNote = null;
      return;
    }
    if (!await notifier.permissionGranted()) {
      await notifier.cancelAll();
      lastScheduled = 0;
      lastNote = 'إذن الإشعارات غير ممنوح';
      return;
    }
    final plan = controller.plan(days: planDays(ios: ios));
    final capped = plan.take(maxScheduled(ios: ios)).toList();
    await notifier.reschedule(capped);
    lastScheduled = capped.length;
    lastNote = null;
  }

  /// Turning an alert on: ask permission first; if refused, keep it off.
  Future<bool> enable(PrayerId p) async {
    if (!await notifier.permissionGranted() && !await notifier.requestPermission()) {
      await sync();
      lastNote = 'إذن الإشعارات غير ممنوح';
      return false;
    }
    await controller.toggleAlert(p, true);
    await sync();
    return true;
  }
}
