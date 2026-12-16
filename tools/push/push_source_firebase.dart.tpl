import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'push_registrar.dart';

/// Firebase Messaging token source (FCM on Android, APNs-backed FCM on iOS).
/// NOT TESTED against a real Firebase project yet: needs real google-services.json / GoogleService-Info.plist.
class FirebaseTokenSource implements PushTokenSource {
  Future<FirebaseMessaging?> _messaging() async {
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final m = FirebaseMessaging.instance;
      final s = await m.requestPermission();
      if (s.authorizationStatus == AuthorizationStatus.denied) return null;
      return m;
    } catch (_) {
      return null; // never crash the app because push is unavailable
    }
  }

  @override
  Future<String?> token() async => (await _messaging())?.getToken();

  @override
  Stream<String> get onRefresh async* {
    final m = await _messaging();
    if (m != null) yield* m.onTokenRefresh;
  }
}

PushTokenSource createPushSource() => FirebaseTokenSource();
