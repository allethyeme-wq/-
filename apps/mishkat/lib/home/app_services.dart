import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../prayer/location_provider.dart';
import '../prayer/prayer_controller.dart';
import '../prayer/prayer_engine.dart';
import '../prayer/prayer_notifier.dart';
import '../tasbih/tasbih_store.dart';

/// Long-lived feature objects shared by the home screen and the section pages.
class AppServices {
  AppServices({
    required this.prayer,
    required this.tasbih,
    required this.scheduler,
    required this.location,
  });
  final PrayerController prayer;
  final TasbihStore tasbih;
  final AlertScheduler scheduler;
  final LocationProvider location;
}

/// Loads the bundled city list and builds the services. Every platform piece
/// (notifications, GPS, catalog, clock) can be replaced in tests.
Future<AppServices> loadAppServices(
  SharedPreferences prefs, {
  required bool featureNotifications,
  required bool Function() notificationsEnabled,
  PrayerNotifier? notifier,
  LocationProvider? location,
  CityCatalog? catalog,
  DateTime Function()? now,
  bool ios = false,
}) async {
  final cat = catalog ?? CityCatalog.parse(await rootBundle.loadString('assets/data/cities.json'));
  final prayer = PrayerController(prefs: prefs, catalog: cat, now: now);
  final scheduler = AlertScheduler(
    controller: prayer,
    notifier: notifier ?? LocalNotifier(),
    featureEnabled: notificationsEnabled,
    ios: ios,
  );
  return AppServices(
    prayer: prayer,
    tasbih: TasbihStore(prefs, now: now),
    scheduler: scheduler,
    location: location ?? GeolocatorProvider(),
  );
}
