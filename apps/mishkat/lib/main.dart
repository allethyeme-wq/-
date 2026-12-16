import 'package:flutter/material.dart';
import 'package:mishkat_shared/mishkat_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'push/push_registrar.dart';
import 'push/push_source.dart';
import 'remote/app_info.dart';
import 'remote/remote_controller.dart';
import 'settings/app_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(MishkatApp(
    preferences: AppPreferences(prefs),
    // Token source stays "none" until a Firebase project is attached (docs/NOTIFICATIONS_SETUP.md).
    pushFactory: (enabled) => PushRegistrar(
      source: createPushSource(),
      register: ({required token, required platform, required appVersion}) =>
          PublicApi(baseUrl: kApiBaseUrl).registerDevice(token: token, platform: platform, appVersion: appVersion),
      prefs: prefs,
      enabled: enabled,
      platform: currentPlatformName(),
      appVersion: kAppVersion,
    ),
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
