import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Daily memorisation reminder settings.
class HifzReminderSettings {
  const HifzReminderSettings({this.on = false, this.hour = 20, this.minute = 0});
  final bool on;
  final int hour;
  final int minute;

  static HifzReminderSettings load(SharedPreferences prefs) {
    final raw = prefs.getString('hifz.reminder.v1');
    if (raw == null) return const HifzReminderSettings();
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return HifzReminderSettings(on: m['on'] as bool, hour: m['h'] as int, minute: m['m'] as int);
  }

  Future<void> save(SharedPreferences prefs) =>
      prefs.setString('hifz.reminder.v1', jsonEncode(<String, Object>{'on': on, 'h': hour, 'm': minute}));
}

/// The next [days] moments (device-local time) at [hour]:[minute] that are still in the future.
List<DateTime> reminderMoments(DateTime now, int hour, int minute, {int days = 14}) {
  final out = <DateTime>[];
  for (var d = 0; d < days + 1 && out.length < days; d++) {
    final t = DateTime(now.year, now.month, now.day + d, hour, minute);
    if (t.isAfter(now)) out.add(t);
  }
  return out;
}

/// Ids 7 000 000+ are reserved for memorisation reminders (prayer alerts use ids above 1 000 000 000).
const int kHifzIdBase = 7000000;

abstract class HifzReminderScheduler {
  Future<bool> requestPermission();
  Future<void> schedule(List<DateTime> moments, String title, String body);
  Future<void> cancel();
}

class LocalHifzReminder implements HifzReminderScheduler {
  final FlutterLocalNotificationsPlugin _p = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _ensure() async {
    if (_ready) return;
    await _p.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
    ));
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    await _ensure();
    if (Platform.isAndroid) {
      return await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      return await _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, sound: true) ?? false;
    }
    return false;
  }

  @override
  Future<void> cancel() async {
    await _ensure();
    for (final r in await _p.pendingNotificationRequests()) {
      if (r.id >= kHifzIdBase && r.id < kHifzIdBase + 1000) await _p.cancel(r.id);
    }
  }

  @override
  Future<void> schedule(List<DateTime> moments, String title, String body) async {
    await cancel();
    const details = NotificationDetails(
      android: AndroidNotificationDetails('hifz_reminder', 'تذكير الحفظ',
          channelDescription: 'تذكير يومي بورد الحفظ والمراجعة', importance: Importance.defaultImportance),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );
    for (var i = 0; i < moments.length; i++) {
      await _p.zonedSchedule(
        kHifzIdBase + i,
        title,
        body,
        tz.TZDateTime.from(moments[i].toUtc(), tz.UTC),
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }
}
