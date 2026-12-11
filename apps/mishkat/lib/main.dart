import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'remote/app_info.dart';
import 'remote/remote_controller.dart';
import 'settings/app_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(MishkatApp(
    preferences: AppPreferences(prefs),
    remoteFactory: (theme) => createRemoteController(
      baseUrl: kApiBaseUrl,
      theme: theme,
      appVersion: kAppVersion,
      platform: currentPlatformName(),
      cache: StringStoreConfigCache(
        read: (k) async => prefs.getString(k),
        write: (k, v) async {
          await prefs.setString(k, v);
        },
      ),
    ),
  ));
}
